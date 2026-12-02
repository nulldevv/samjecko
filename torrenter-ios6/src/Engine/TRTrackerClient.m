#import "TRTrackerClient.h"
#import "TRCommon.h"
#import "TRHTTPRequest.h"
#import "TRBencode.h"
#import "TRSettings.h"
#import <sys/socket.h>
#import <netinet/in.h>
#import <arpa/inet.h>
#import <netdb.h>
#import <unistd.h>
#import <fcntl.h>

static NSString *TREscapeBinaryString(NSData *data)
{
    const unsigned char *b = data.bytes;
    NSMutableString *str = [NSMutableString stringWithCapacity:data.length * 3];
    for (NSUInteger i = 0; i < data.length; i++) {
        unsigned char c = b[i];
        if ((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9') || c == '-' || c == '_' || c == '.' || c == '~') {
            [str appendFormat:@"%c", c];
        } else {
            [str appendFormat:@"%%%02X", c];
        }
    }
    return [str copy];
}

@implementation TRTrackerClient

+ (instancetype)sharedClient
{
    static TRTrackerClient *shared;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        shared = [[TRTrackerClient alloc] init];
        shared.peerId = TRPeerIdGenerate();
        shared.port = [TRSettings sharedSettings].listenPort;
    });
    return shared;
}

- (void)announceTorrentToAllTrackers:(TRTorrent *)torrent event:(NSString *)event completion:(void (^)(NSArray *discoveredPeers))completion
{
    if (!torrent.trackers.count) {
        if (completion) completion(@[]);
        return;
    }

    NSMutableArray *allPeers = [NSMutableArray array];
    dispatch_group_t group = dispatch_group_create();

    for (TRTrackerItem *tr in torrent.trackers) {
        dispatch_group_enter(group);
        [self announceTorrent:torrent tracker:tr event:event completion:^(NSArray *peers, NSError *error) {
            if (peers.count) {
                @synchronized(allPeers) {
                    [allPeers addObjectsFromArray:peers];
                }
            }
            dispatch_group_leave(group);
        }];
    }

    dispatch_group_notify(group, dispatch_get_main_queue(), ^{
        if (completion) completion([allPeers copy]);
    });
}

- (void)announceTorrent:(TRTorrent *)torrent tracker:(TRTrackerItem *)tracker event:(NSString *)event completion:(void (^)(NSArray *peers, NSError *error))completion
{
    if (!tracker.url.length || !torrent.infoHash.length) {
        if (completion) completion(nil, TRMakeError(TRErrorTracker, @"Invalid tracker URL or info hash"));
        return;
    }

    tracker.status = TRTrackerStatusUpdating;
    tracker.statusMessage = L(@"Contacting tracker...");

    if ([tracker.url hasPrefix:@"udp://"]) {
        [self announceUDP:torrent tracker:tracker event:event completion:completion];
    } else {
        [self announceHTTP:torrent tracker:tracker event:event completion:completion];
    }
}

#pragma mark - HTTP / HTTPS Tracker

- (void)announceHTTP:(TRTorrent *)torrent tracker:(TRTrackerItem *)tracker event:(NSString *)event completion:(void (^)(NSArray *peers, NSError *error))completion
{
    NSURL *url = [NSURL URLWithString:tracker.url];
    if (!url || !url.host) {
        tracker.status = TRTrackerStatusError;
        tracker.statusMessage = L(@"Invalid URL");
        if (completion) completion(nil, TRMakeError(TRErrorTracker, @"Invalid tracker URL"));
        return;
    }

    NSString *host = url.host;
    BOOL secure = [url.scheme.lowercaseString isEqualToString:@"https"];
    NSInteger port = url.port ? [url.port integerValue] : (secure ? 443 : 80);

    unsigned long long left = (torrent.totalSize > torrent.downloadedBytes) ? (torrent.totalSize - torrent.downloadedBytes) : 0;
    NSString *escapedInfoHash = TREscapeBinaryString(torrent.infoHash);
    NSString *escapedPeerId = TREscapeBinaryString([self.peerId dataUsingEncoding:NSUTF8StringEncoding]);

    NSMutableString *query = [NSMutableString stringWithFormat:@"info_hash=%@&peer_id=%@&port=%ld&uploaded=%llu&downloaded=%llu&left=%llu&compact=1",
                              escapedInfoHash, escapedPeerId, (long)self.port, torrent.uploadedBytes, torrent.downloadedBytes, left];
    if (event.length) {
        [query appendFormat:@"&event=%@", event];
    }

    NSString *basePath = url.path.length ? url.path : @"/announce";
    NSString *fullPath = [NSString stringWithFormat:@"%@?%@", basePath, query];

    TRHTTPRequest *req = [TRHTTPRequest requestWithMethod:@"GET" host:host path:fullPath];
    req.port = port;
    req.secure = secure;
    req.connectTimeout = 10;
    req.readTimeout = 15;

    __weak typeof(self) weakSelf = self;
    req.onComplete = ^(NSInteger status, NSData *body, NSError *error) {
        if (error || status != 200 || !body.length) {
            tracker.status = TRTrackerStatusError;
            tracker.statusMessage = error ? error.localizedDescription : [NSString stringWithFormat:@"HTTP error %ld", (long)status];
            if (completion) completion(nil, error ?: TRMakeError(TRErrorTracker, tracker.statusMessage));
            return;
        }

        NSError *bErr = nil;
        NSDictionary *dict = [TRBencode decodeData:body error:&bErr];
        if (![dict isKindOfClass:[NSDictionary class]] || bErr) {
            tracker.status = TRTrackerStatusError;
            tracker.statusMessage = L(@"Invalid response");
            if (completion) completion(nil, TRMakeError(TRErrorTracker, @"Bencode decode failure"));
            return;
        }

        NSString *failure = dict[@"failure reason"];
        if (failure.length) {
            tracker.status = TRTrackerStatusError;
            tracker.statusMessage = failure;
            if (completion) completion(nil, TRMakeError(TRErrorTracker, failure));
            return;
        }

        tracker.status = TRTrackerStatusWorking;
        tracker.lastAnnounce = [NSDate date];
        if (dict[@"interval"]) {
            tracker.nextInterval = [dict[@"interval"] doubleValue];
        }
        if (dict[@"complete"]) tracker.seeders = [dict[@"complete"] integerValue];
        if (dict[@"incomplete"]) tracker.leechers = [dict[@"incomplete"] integerValue];
        tracker.statusMessage = [NSString stringWithFormat:@"Working (%ld seeders, %ld leechers)", (long)tracker.seeders, (long)tracker.leechers];

        NSArray *peers = [weakSelf parsePeersFromObject:dict[@"peers"]];
        if (completion) completion(peers, nil);
    };

    [req start];
}

#pragma mark - UDP Tracker (BEP 15)

- (void)announceUDP:(TRTorrent *)torrent tracker:(TRTrackerItem *)tracker event:(NSString *)event completion:(void (^)(NSArray *peers, NSError *error))completion
{
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        NSURL *url = [NSURL URLWithString:tracker.url];
        NSString *host = url.host;
        int port = url.port ? [url.port intValue] : 1337;

        if (!host.length) {
            NSString *s = tracker.url;
            NSRange r = [s rangeOfString:@"://"];
            if (r.location != NSNotFound) {
                s = [s substringFromIndex:r.location + 3];
            }
            NSRange slash = [s rangeOfString:@"/"];
            if (slash.location != NSNotFound) {
                s = [s substringToIndex:slash.location];
            }
            NSRange colon = [s rangeOfString:@":"];
            if (colon.location != NSNotFound) {
                host = [s substringToIndex:colon.location];
                port = [[s substringFromIndex:colon.location + 1] intValue];
            } else {
                host = s;
            }
        }

        if (!host.length) {
            TRMain(^{
                tracker.status = TRTrackerStatusError;
                tracker.statusMessage = L(@"Invalid URL");
                if (completion) completion(nil, TRMakeError(TRErrorTracker, @"Invalid tracker host"));
            });
            return;
        }

        struct addrinfo hints, *res;
        memset(&hints, 0, sizeof(hints));
        hints.ai_family = AF_INET;
        hints.ai_socktype = SOCK_DGRAM;

        char portStr[16];
        snprintf(portStr, sizeof(portStr), "%d", port);

        if (getaddrinfo([host UTF8String], portStr, &hints, &res) != 0) {
            TRMain(^{
                tracker.status = TRTrackerStatusError;
                tracker.statusMessage = L(@"DNS error");
                if (completion) completion(nil, TRMakeError(TRErrorTracker, @"DNS resolution failed"));
            });
            return;
        }

        int sock = socket(res->ai_family, res->ai_socktype, res->ai_protocol);
        if (sock < 0) {
            freeaddrinfo(res);
            TRMain(^{
                tracker.status = TRTrackerStatusError;
                tracker.statusMessage = L(@"Socket error");
                if (completion) completion(nil, TRMakeError(TRErrorTracker, @"Socket creation failed"));
            });
            return;
        }

        // Set socket timeout: 3 seconds
        struct timeval tv;
        tv.tv_sec = 3;
        tv.tv_usec = 0;
        setsockopt(sock, SOL_SOCKET, SO_RCVTIMEO, &tv, sizeof(tv));
        setsockopt(sock, SOL_SOCKET, SO_SNDTIMEO, &tv, sizeof(tv));

        // 1. Connect Request
        uint32_t transactionId = (uint32_t)arc4random();
        uint64_t protocolId = 0x41727101980ULL; // Magic constant
        uint32_t actionConnect = 0;

        unsigned char connectReq[16];
        uint64_t protoBE = OSSwapHostToBigInt64(protocolId);
        uint32_t actionBE = OSSwapHostToBigInt32(actionConnect);
        uint32_t transBE = OSSwapHostToBigInt32(transactionId);
        memcpy(connectReq, &protoBE, 8);
        memcpy(connectReq + 8, &actionBE, 4);
        memcpy(connectReq + 12, &transBE, 4);

        if (sendto(sock, connectReq, 16, 0, res->ai_addr, res->ai_addrlen) < 0) {
            close(sock);
            freeaddrinfo(res);
            TRMain(^{
                tracker.status = TRTrackerStatusError;
                tracker.statusMessage = L(@"UDP send failed");
                if (completion) completion(nil, TRMakeError(TRErrorTracker, @"UDP connect request failed"));
            });
            return;
        }

        // Receive connect response
        unsigned char connectResp[16];
        ssize_t r = recvfrom(sock, connectResp, 16, 0, NULL, NULL);
        if (r < 16) {
            close(sock);
            freeaddrinfo(res);
            TRMain(^{
                tracker.status = TRTrackerStatusError;
                tracker.statusMessage = L(@"UDP timeout");
                if (completion) completion(nil, TRMakeError(TRErrorTracker, @"UDP connect timeout"));
            });
            return;
        }

        uint32_t respAction = TRReadBigUInt32(connectResp);
        uint32_t respTrans = TRReadBigUInt32(connectResp + 4);
        uint64_t connectionId = TRReadBigUInt64(connectResp + 8);

        if (respAction != 0 || respTrans != transactionId) {
            close(sock);
            freeaddrinfo(res);
            TRMain(^{
                tracker.status = TRTrackerStatusError;
                tracker.statusMessage = L(@"UDP protocol error");
                if (completion) completion(nil, TRMakeError(TRErrorTracker, @"UDP connect invalid response"));
            });
            return;
        }

        // 2. Announce Request (98 bytes)
        unsigned char announceReq[98];
        uint64_t connIdBE = OSSwapHostToBigInt64(connectionId);
        uint32_t actionAnnounceBE = OSSwapHostToBigInt32(1); // action 1 = announce
        transactionId = (uint32_t)arc4random();
        uint32_t transAnnounceBE = OSSwapHostToBigInt32(transactionId);

        memcpy(announceReq, &connIdBE, 8);
        memcpy(announceReq + 8, &actionAnnounceBE, 4);
        memcpy(announceReq + 12, &transAnnounceBE, 4);
        memcpy(announceReq + 16, torrent.infoHash.bytes, 20);
        memcpy(announceReq + 36, [self.peerId UTF8String], 20);

        uint64_t downloadedBE = OSSwapHostToBigInt64(torrent.downloadedBytes);
        unsigned long long leftBytes = (torrent.totalSize > torrent.downloadedBytes) ? (torrent.totalSize - torrent.downloadedBytes) : 0;
        uint64_t leftBE = OSSwapHostToBigInt64(leftBytes);
        uint64_t uploadedBE = OSSwapHostToBigInt64(torrent.uploadedBytes);

        memcpy(announceReq + 56, &downloadedBE, 8);
        memcpy(announceReq + 64, &leftBE, 8);
        memcpy(announceReq + 72, &uploadedBE, 8);

        uint32_t eventCode = 0; // 0 = none, 1 = completed, 2 = started, 3 = stopped
        if ([event isEqualToString:@"started"]) eventCode = 2;
        else if ([event isEqualToString:@"completed"]) eventCode = 1;
        else if ([event isEqualToString:@"stopped"]) eventCode = 3;

        uint32_t eventBE = OSSwapHostToBigInt32(eventCode);
        memcpy(announceReq + 80, &eventBE, 4);

        uint32_t ipBE = 0; // default 0
        uint32_t keyBE = (uint32_t)arc4random();
        int32_t numWantBE = OSSwapHostToBigInt32(-1); // default -1
        uint16_t portBE = OSSwapHostToBigInt16((uint16_t)self.port);

        memcpy(announceReq + 84, &ipBE, 4);
        memcpy(announceReq + 88, &keyBE, 4);
        memcpy(announceReq + 92, &numWantBE, 4);
        memcpy(announceReq + 96, &portBE, 2);

        if (sendto(sock, announceReq, 98, 0, res->ai_addr, res->ai_addrlen) < 0) {
            close(sock);
            freeaddrinfo(res);
            TRMain(^{
                tracker.status = TRTrackerStatusError;
                tracker.statusMessage = L(@"Announce send failed");
                if (completion) completion(nil, TRMakeError(TRErrorTracker, @"UDP announce send failed"));
            });
            return;
        }

        // Receive announce response (at least 20 bytes: action 4, trans 4, interval 4, leechers 4, seeders 4 + peers...)
        unsigned char announceResp[1024];
        ssize_t respLen = recvfrom(sock, announceResp, sizeof(announceResp), 0, NULL, NULL);
        close(sock);
        freeaddrinfo(res);

        if (respLen < 20) {
            TRMain(^{
                tracker.status = TRTrackerStatusError;
                tracker.statusMessage = L(@"Announce timeout");
                if (completion) completion(nil, TRMakeError(TRErrorTracker, @"UDP announce timeout"));
            });
            return;
        }

        uint32_t aRespAction = TRReadBigUInt32(announceResp);
        uint32_t aRespTrans = TRReadBigUInt32(announceResp + 4);
        if (aRespAction != 1 || aRespTrans != transactionId) {
            TRMain(^{
                tracker.status = TRTrackerStatusError;
                tracker.statusMessage = L(@"Invalid announce response");
                if (completion) completion(nil, TRMakeError(TRErrorTracker, @"UDP announce mismatched transaction"));
            });
            return;
        }

        uint32_t interval = TRReadBigUInt32(announceResp + 8);
        uint32_t leechers = TRReadBigUInt32(announceResp + 12);
        uint32_t seeders = TRReadBigUInt32(announceResp + 16);

        // Peers compact bytes
        NSData *peersData = [NSData dataWithBytes:announceResp + 20 length:(NSUInteger)(respLen - 20)];
        NSArray *peers = [self parseCompactPeersData:peersData];

        TRMain(^{
            tracker.status = TRTrackerStatusWorking;
            tracker.lastAnnounce = [NSDate date];
            tracker.nextInterval = interval;
            tracker.seeders = seeders;
            tracker.leechers = leechers;
            tracker.statusMessage = [NSString stringWithFormat:@"Working (%ld seeders, %ld leechers)", (long)seeders, (long)leechers];
            TRLog(@"Tracker %@ answered: %lu peers, %ld seeders, %ld leechers", tracker.url, (unsigned long)peers.count, (long)seeders, (long)leechers);
            if (completion) completion(peers, nil);
        });
    });
}

#pragma mark - Peer Parsing

- (NSArray *)parsePeersFromObject:(id)obj
{
    if ([obj isKindOfClass:[NSData class]]) {
        return [self parseCompactPeersData:(NSData *)obj];
    } else if ([obj isKindOfClass:[NSString class]]) {
        NSData *d = [(NSString *)obj dataUsingEncoding:NSISOLatin1StringEncoding];
        return [self parseCompactPeersData:d];
    } else if ([obj isKindOfClass:[NSArray class]]) {
        NSMutableArray *peers = [NSMutableArray array];
        for (NSDictionary *pDict in (NSArray *)obj) {
            if ([pDict isKindOfClass:[NSDictionary class]]) {
                NSString *ip = pDict[@"ip"];
                NSInteger port = [pDict[@"port"] integerValue];
                if (ip.length && port > 0) {
                    [peers addObject:[[TRPeerItem alloc] initWithIP:ip port:port]];
                }
            }
        }
        return [peers copy];
    }
    return @[];
}

- (NSArray *)parseCompactPeersData:(NSData *)data
{
    if (data.length < 6) return @[];
    NSUInteger count = data.length / 6;
    const unsigned char *b = data.bytes;
    NSMutableArray *peers = [NSMutableArray arrayWithCapacity:count];

    for (NSUInteger i = 0; i < count; i++) {
        const unsigned char *p = b + (i * 6);
        NSString *ip = [NSString stringWithFormat:@"%u.%u.%u.%u", p[0], p[1], p[2], p[3]];
        uint16_t port = (uint16_t)((p[4] << 8) | p[5]);
        if (port > 0) {
            [peers addObject:[[TRPeerItem alloc] initWithIP:ip port:port]];
        }
    }
    return [peers copy];
}

@end
