#import "TRTorrentManager.h"
#import "TRCommon.h"
#import "TRSettings.h"
#import "TRDiskManager.h"
#import "TRTrackerClient.h"
#import "TRPeerWire.h"
#import "TRPiecePicker.h"
#import "TRBackgroundManager.h"
#import "TRHTTPRequest.h"

@interface TRTorrentSession : NSObject <TRPeerWireDelegate>
@property (nonatomic, strong) TRTorrent *torrent;
@property (nonatomic, strong) NSMutableArray *activePeerWires;
@property (nonatomic, strong) NSMutableSet *inFlightPieces;
@property (nonatomic, strong) NSMutableDictionary *inFlightBlocks; // pieceIndex -> NSMutableIndexSet (offsets requested)
@property (nonatomic, strong) NSMutableDictionary *receivedBlocks; // pieceIndex -> NSMutableIndexSet (offsets received)
@property (nonatomic, strong) NSMutableDictionary *receivedMetadataPieces; // pieceIndex -> NSData
@property (nonatomic, assign) unsigned long long bytesDownloadedInWindow;
@property (nonatomic, assign) unsigned long long bytesUploadedInWindow;
- (void)requestNextBlocksForPeerWire:(TRPeerWire *)peerWire;
@end

@implementation TRTorrentSession
- (instancetype)init
{
    self = [super init];
    if (self) {
        _activePeerWires = [NSMutableArray array];
        _inFlightPieces = [NSMutableSet set];
        _inFlightBlocks = [NSMutableDictionary dictionary];
        _receivedBlocks = [NSMutableDictionary dictionary];
        _receivedMetadataPieces = [NSMutableDictionary dictionary];
    }
    return self;
}

- (void)requestNextBlocksForPeerWire:(TRPeerWire *)peerWire
{
    if (!_torrent.hasMetadata || peerWire.peerChoking || !peerWire.isConnected) return;

    for (int q = 0; q < 4; q++) {
        NSUInteger assignedPiece = NSNotFound;
        NSUInteger nextOffset = 0;

        for (NSNumber *pNum in _inFlightPieces) {
            NSUInteger pIdx = [pNum unsignedIntegerValue];
            if (![peerWire peerHasPiece:pIdx]) continue;

            NSUInteger pLen = _torrent.pieceLength;
            if (pIdx == _torrent.pieceCount - 1) {
                unsigned long long remainder = _torrent.totalSize % _torrent.pieceLength;
                pLen = (remainder == 0) ? _torrent.pieceLength : (NSUInteger)remainder;
            }

            NSMutableIndexSet *offsets = [_inFlightBlocks objectForKey:pNum];
            NSUInteger numBlocks = (pLen + 16383) / 16384;
            if (offsets.count < numBlocks) {
                for (NSUInteger b = 0; b < numBlocks; b++) {
                    NSUInteger off = b * 16384;
                    if (![offsets containsIndex:off]) {
                        assignedPiece = pIdx;
                        nextOffset = off;
                        break;
                    }
                }
            }
            if (assignedPiece != NSNotFound) break;
        }

        if (assignedPiece == NSNotFound) {
            NSInteger newIdx = [TRPiecePicker selectNextPieceIndexForTorrent:_torrent sequential:_torrent.isSequential inFlightPieces:_inFlightPieces peerWire:peerWire];
            if (newIdx >= 0) {
                assignedPiece = (NSUInteger)newIdx;
                nextOffset = 0;
                [_inFlightPieces addObject:@(assignedPiece)];
                [_inFlightBlocks setObject:[NSMutableIndexSet indexSet] forKey:@(assignedPiece)];
            }
        }

        if (assignedPiece != NSNotFound) {
            NSUInteger pLen = _torrent.pieceLength;
            if (assignedPiece == _torrent.pieceCount - 1) {
                unsigned long long remainder = _torrent.totalSize % _torrent.pieceLength;
                pLen = (remainder == 0) ? _torrent.pieceLength : (NSUInteger)remainder;
            }
            NSUInteger blockLen = MIN(16384, pLen - nextOffset);
            if (blockLen > 0) {
                NSMutableIndexSet *offsets = [_inFlightBlocks objectForKey:@(assignedPiece)];
                [offsets addIndex:nextOffset];
                [peerWire requestBlockForPieceIndex:assignedPiece offset:nextOffset length:blockLen];
            }
        } else {
            TRLog(@"[Session] Peer %@ has no needed pieces or all requested", peerWire.peerItem.ip);
            break;
        }
    }
}

- (void)peerWireDidUnchoke:(TRPeerWire *)peerWire
{
    [self requestNextBlocksForPeerWire:peerWire];
}

- (void)peerWire:(TRPeerWire *)peerWire didReceiveBlockData:(NSData *)data pieceIndex:(NSUInteger)pieceIndex offset:(NSUInteger)offset
{
    _bytesDownloadedInWindow += data.length;
    _torrent.downloadedBytes += data.length;
    if (_torrent.downloadedBytes > _torrent.totalSize) _torrent.downloadedBytes = _torrent.totalSize;

    NSError *writeErr = nil;
    BOOL wrote = [[TRDiskManager sharedManager] writeBlockData:data forTorrent:_torrent pieceIndex:pieceIndex offset:offset error:&writeErr];
    if (!wrote || writeErr) {
        TRLog(@"[Disk] Failed to write block piece=%lu off=%lu len=%lu: %@", (unsigned long)pieceIndex, (unsigned long)offset, (unsigned long)data.length, writeErr);
    }

    NSUInteger pieceLen = _torrent.pieceLength;
    if (pieceIndex == _torrent.pieceCount - 1) {
        unsigned long long remainder = _torrent.totalSize % _torrent.pieceLength;
        pieceLen = (remainder == 0) ? _torrent.pieceLength : (NSUInteger)remainder;
    }

    NSMutableIndexSet *recOffsets = [_receivedBlocks objectForKey:@(pieceIndex)];
    if (!recOffsets) {
        recOffsets = [NSMutableIndexSet indexSet];
        [_receivedBlocks setObject:recOffsets forKey:@(pieceIndex)];
    }
    [recOffsets addIndex:offset];

    NSUInteger numBlocks = (pieceLen + 16383) / 16384;
    if (recOffsets.count >= numBlocks) {
        BOOL valid = [[TRDiskManager sharedManager] verifyPieceForTorrent:_torrent pieceIndex:pieceIndex];
        if (valid) {
            [_torrent markPieceComplete:pieceIndex];
            [_inFlightPieces removeObject:@(pieceIndex)];
            [_inFlightBlocks removeObjectForKey:@(pieceIndex)];
            [_receivedBlocks removeObjectForKey:@(pieceIndex)];
            TRLog(@"Piece %lu verified! (total %llu / %llu bytes, %.1f%%)", (unsigned long)pieceIndex, _torrent.downloadedBytes, _torrent.totalSize, _torrent.progress * 100.0);
            for (TRPeerWire *pw in _activePeerWires) {
                [pw sendHavePiece:pieceIndex];
            }
            if (_torrent.state == TRTorrentStateCompleted) {
                TRLog(@"Torrent %@ finished downloading!", _torrent.name);
                [[TRBackgroundManager sharedManager] postCompletionNotificationForTorrent:_torrent];
            }
        } else {
            TRLog(@"Piece %lu failed hash check, re-downloading", (unsigned long)pieceIndex);
            // Hash failed, re-download piece
            [_inFlightPieces removeObject:@(pieceIndex)];
            [_inFlightBlocks removeObjectForKey:@(pieceIndex)];
            [_receivedBlocks removeObjectForKey:@(pieceIndex)];
        }
    }

    // Keep downloading blocks
    [self requestNextBlocksForPeerWire:peerWire];
}

- (void)peerWireDidDisconnect:(TRPeerWire *)peerWire error:(NSError *)error
{
    [_activePeerWires removeObject:peerWire];
    if (_activePeerWires.count == 0) {
        [_inFlightPieces removeAllObjects];
        [_inFlightBlocks removeAllObjects];
        [_receivedBlocks removeAllObjects];
    }
}

- (void)peerWire:(TRPeerWire *)peerWire didUpdateBitfield:(NSData *)bitfield
{
    [self requestNextBlocksForPeerWire:peerWire];
}

- (void)peerWire:(TRPeerWire *)peerWire didReceiveMetadataPiece:(NSUInteger)piece totalSize:(NSUInteger)totalSize data:(NSData *)data
{
    if (_torrent.hasMetadata || !data.length || totalSize == 0) return;

    _receivedMetadataPieces[@(piece)] = data;
    NSUInteger numPieces = (totalSize + 16383) / 16384;
    if (_receivedMetadataPieces.count < numPieces) {
        for (NSUInteger i = 0; i < numPieces; i++) {
            if (!_receivedMetadataPieces[@(i)]) {
                [peerWire requestMetadataPiece:i];
                break;
            }
        }
        return;
    }

    NSMutableData *fullInfo = [NSMutableData dataWithCapacity:totalSize];
    for (NSUInteger i = 0; i < numPieces; i++) {
        NSData *part = _receivedMetadataPieces[@(i)];
        if (part) [fullInfo appendData:part];
    }

    NSError *err = nil;
    if ([_torrent populateMetadataWithInfoData:fullInfo error:&err]) {
        TRLog(@"Metadata successfully resolved via ut_metadata for %@", _torrent.name);
        [[TRDiskManager sharedManager] prepareStorageForTorrent:_torrent error:nil];
        [[TRTorrentManager sharedManager] saveState];
        [[NSNotificationCenter defaultCenter] postNotificationName:TRTorrentsUpdatedNotification object:[TRTorrentManager sharedManager]];
        for (TRPeerWire *pw in _activePeerWires) {
            [self requestNextBlocksForPeerWire:pw];
        }
    } else {
        TRLog(@"Failed to populate assembled ut_metadata (%lu bytes): %@", (unsigned long)fullInfo.length, err);
    }
}

@end

@interface TRTorrentManager () {
    NSMutableArray *_torrents;
    NSMutableDictionary *_sessions; // key: infoHashHex -> TRTorrentSession
    NSTimer *_statsTimer;
}
@end

@implementation TRTorrentManager

+ (instancetype)sharedManager
{
    static TRTorrentManager *shared;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        shared = [[TRTorrentManager alloc] init];
        [shared loadState];
    });
    return shared;
}

- (instancetype)init
{
    self = [super init];
    if (self) {
        _torrents = [NSMutableArray array];
        _sessions = [NSMutableDictionary dictionary];
    }
    return self;
}

- (void)start
{
    if (!_statsTimer) {
        _statsTimer = [NSTimer scheduledTimerWithTimeInterval:1.0 target:self selector:@selector(tick:) userInfo:nil repeats:YES];
    }
}

- (void)stop
{
    [_statsTimer invalidate];
    _statsTimer = nil;
    [self saveState];
    [[TRBackgroundManager sharedManager] stopBackgroundKeepalive];
}

- (NSArray *)torrents
{
    return [_torrents copy];
}

- (TRTorrent *)torrentForHashHex:(NSString *)hashHex
{
    if (!hashHex.length) return nil;
    NSString *needle = [hashHex lowercaseString];
    for (TRTorrent *t in _torrents) {
        if ([[t.infoHashHex lowercaseString] isEqualToString:needle]) return t;
    }
    return nil;
}

- (TRTorrent *)addTorrentWithData:(NSData *)data savePath:(NSString *)path error:(NSError **)error
{
    NSString *targetPath = path ?: [TRSettings sharedSettings].downloadPath;
    TRTorrent *torrent = [[TRTorrent alloc] initWithTorrentData:data savePath:targetPath error:error];
    if (!torrent) return nil;

    TRTorrent *existing = [self torrentForHashHex:torrent.infoHashHex];
    if (existing) {
        if (error) *error = TRMakeError(TRErrorInvalidTorrent, L(@"Torrent already exists"));
        return existing;
    }

    [[TRDiskManager sharedManager] prepareStorageForTorrent:torrent error:nil];
    [_torrents addObject:torrent];
    [self saveState];

    [[NSNotificationCenter defaultCenter] postNotificationName:TRTorrentsUpdatedNotification object:self];
    return torrent;
}

- (TRTorrent *)addTorrentWithMagnetURI:(NSString *)uri savePath:(NSString *)path error:(NSError **)error
{
    NSString *targetPath = path ?: [TRSettings sharedSettings].downloadPath;
    TRTorrent *torrent = [[TRTorrent alloc] initWithMagnetURI:uri savePath:targetPath error:error];
    if (!torrent) return nil;

    TRTorrent *existing = [self torrentForHashHex:torrent.infoHashHex];
    if (existing) {
        if (error) *error = TRMakeError(TRErrorInvalidTorrent, L(@"Torrent already exists"));
        return existing;
    }

    [_torrents addObject:torrent];
    [self saveState];

    [self fetchMetadataForTorrent:torrent completion:nil];

    [[NSNotificationCenter defaultCenter] postNotificationName:TRTorrentsUpdatedNotification object:self];
    return torrent;
}

- (void)fetchMetadataForTorrent:(TRTorrent *)torrent completion:(void (^)(BOOL success))completion
{
    if (torrent.hasMetadata) {
        if (completion) completion(YES);
        return;
    }

    NSString *upperHash = [torrent.infoHashHex uppercaseString];
    NSArray *candidates = @[
        [NSString stringWithFormat:@"https://itorrents.net/torrent/%@.torrent", upperHash],
        [NSString stringWithFormat:@"http://itorrents.net/torrent/%@.torrent", upperHash],
        [NSString stringWithFormat:@"https://itorrents.org/torrent/%@.torrent", upperHash],
        [NSString stringWithFormat:@"http://itorrents.org/torrent/%@.torrent", upperHash],
        [NSString stringWithFormat:@"https://torrage.info/torrent.php?h=%@", upperHash]
    ];

    __block NSUInteger idx = 0;
    void (^__block tryNext)(void);
    tryNext = ^{
        if (idx >= candidates.count) {
            TRLog(@"All HTTP metadata candidates exhausted for %@", torrent.name);
            if (completion) completion(NO);
            return;
        }
        NSString *urlStr = candidates[idx++];
        NSURL *url = [NSURL URLWithString:urlStr];
        if (!url || !url.host) {
            tryNext();
            return;
        }
        BOOL secure = [url.scheme.lowercaseString isEqualToString:@"https"];
        NSInteger port = url.port ? [url.port integerValue] : (secure ? 443 : 80);
        NSString *path = url.path.length ? url.path : @"/";
        if (url.query.length) {
            path = [NSString stringWithFormat:@"%@?%@", path, url.query];
        }
        TRHTTPRequest *req = [TRHTTPRequest requestWithMethod:@"GET" host:url.host path:path];
        req.port = port;
        req.secure = secure;
        req.connectTimeout = 10;
        req.readTimeout = 15;
        req.headers = @{ @"User-Agent": @"Mozilla/5.0 (Torrenter/0.1)" };
        req.onComplete = ^(NSInteger status, NSData *body, NSError *error) {
            if (status == 200 && body.length > 0) {
                NSError *mErr = nil;
                if ([torrent populateMetadataWithTorrentData:body error:&mErr]) {
                    TRLog(@"Metadata fetched and populated via HTTP (%lu bytes) for %@", (unsigned long)body.length, torrent.name);
                    [[TRDiskManager sharedManager] prepareStorageForTorrent:torrent error:nil];
                    [self saveState];
                    [[NSNotificationCenter defaultCenter] postNotificationName:TRTorrentsUpdatedNotification object:self];
                    if (completion) completion(YES);
                    return;
                } else {
                    TRLog(@"Failed to populate metadata with body (%lu bytes): %@", (unsigned long)body.length, mErr);
                }
            } else {
                TRLog(@"HTTP metadata candidate %@ status %ld error %@", urlStr, (long)status, error);
            }
            tryNext();
        };
        [req start];
    };

    tryNext();
}

- (void)startTorrent:(TRTorrent *)torrent
{
    if (!torrent) return;

    torrent.state = TRTorrentStateDownloading;
    TRTorrentSession *session = _sessions[torrent.infoHashHex];
    if (!session) {
        session = [[TRTorrentSession alloc] init];
        session.torrent = torrent;
        _sessions[torrent.infoHashHex] = session;
    }

    [[TRBackgroundManager sharedManager] startBackgroundKeepalive];

    // If metadata is missing (e.g. magnet link), fetch it concurrently
    if (!torrent.hasMetadata) {
        [self fetchMetadataForTorrent:torrent completion:^(BOOL success) {
            if (success) {
                for (TRPeerWire *pw in session.activePeerWires) {
                    [session requestNextBlocksForPeerWire:pw];
                }
            }
        }];
    }

    void (^connectAvailablePeers)(void) = ^{
        @synchronized(torrent.peers) {
            for (TRPeerItem *peer in torrent.peers) {
                if (session.activePeerWires.count >= 25) break;
                BOOL connected = NO;
                for (TRPeerWire *pw in session.activePeerWires) {
                    if ([pw.peerItem.ip isEqualToString:peer.ip] && pw.peerItem.port == peer.port) {
                        connected = YES; break;
                    }
                }
                if (!connected) {
                    TRPeerWire *wire = [[TRPeerWire alloc] initWithPeerItem:peer torrent:torrent myPeerId:[TRTrackerClient sharedClient].peerId];
                    wire.delegate = session;
                    [session.activePeerWires addObject:wire];
                    [wire connect];
                }
            }
        }
    };

    // Announce to each tracker in parallel
    for (TRTrackerItem *tr in torrent.trackers) {
        [[TRTrackerClient sharedClient] announceTorrent:torrent tracker:tr event:@"started" completion:^(NSArray *discoveredPeers, NSError *error) {
            if (discoveredPeers.count) {
                @synchronized(torrent.peers) {
                    for (TRPeerItem *p in discoveredPeers) {
                        BOOL exists = NO;
                        for (TRPeerItem *ep in torrent.peers) {
                            if ([ep.ip isEqualToString:p.ip] && ep.port == p.port) {
                                exists = YES;
                                break;
                            }
                        }
                        if (!exists) {
                            [torrent.peers addObject:p];
                        }
                    }
                }
                connectAvailablePeers();
            }
        }];
    }

    [[NSNotificationCenter defaultCenter] postNotificationName:TRTorrentStatusDidChangeNotification object:torrent];
}

- (void)pauseTorrent:(TRTorrent *)torrent
{
    if (!torrent) return;
    torrent.state = TRTorrentStatePaused;
    torrent.downloadSpeed = 0.0;
    torrent.uploadSpeed = 0.0;

    TRTorrentSession *session = _sessions[torrent.infoHashHex];
    if (session) {
        for (TRPeerWire *pw in session.activePeerWires) {
            [pw disconnect];
        }
        [session.activePeerWires removeAllObjects];
        [_sessions removeObjectForKey:torrent.infoHashHex];
    }

    if (_sessions.count == 0) {
        [[TRBackgroundManager sharedManager] stopBackgroundKeepalive];
    }

    [[NSNotificationCenter defaultCenter] postNotificationName:TRTorrentStatusDidChangeNotification object:torrent];
}

- (void)removeTorrent:(TRTorrent *)torrent deleteFiles:(BOOL)deleteFiles
{
    if (!torrent) return;
    [self pauseTorrent:torrent];

    if (deleteFiles) {
        [[TRDiskManager sharedManager] removeFilesForTorrent:torrent deleteData:YES error:nil];
    }

    [_torrents removeObject:torrent];
    [self saveState];

    [[NSNotificationCenter defaultCenter] postNotificationName:TRTorrentsUpdatedNotification object:self];
}

- (void)startTorrentWithHash:(NSString *)hashHex
{
    TRTorrent *t = [self torrentForHashHex:hashHex];
    if (t) [self startTorrent:t];
}

- (void)pauseTorrentWithHash:(NSString *)hashHex
{
    TRTorrent *t = [self torrentForHashHex:hashHex];
    if (t) [self pauseTorrent:t];
}

- (void)tick:(NSTimer *)timer
{
    double dlTotal = 0.0;
    double ulTotal = 0.0;

    for (TRTorrent *t in _torrents) {
        TRTorrentSession *s = _sessions[t.infoHashHex];
        if (s && t.state == TRTorrentStateDownloading) {
            t.downloadSpeed = (double)s.bytesDownloadedInWindow;
            t.uploadSpeed = (double)s.bytesUploadedInWindow;
            s.bytesDownloadedInWindow = 0;
            s.bytesUploadedInWindow = 0;

            dlTotal += t.downloadSpeed;
            ulTotal += t.uploadSpeed;

            // Pipeline piece requests to connected peers
            for (TRPeerWire *pw in s.activePeerWires) {
                if (pw.isConnected && !pw.peerChoking) {
                    [s requestNextBlocksForPeerWire:pw];
                }
            }

            // Maintain active peer swarm (connect up to 25 peers)
            if (s.activePeerWires.count < 25 && t.peers.count > 0) {
                @synchronized(t.peers) {
                    for (TRPeerItem *candidate in t.peers) {
                        if (s.activePeerWires.count >= 25) break;
                        BOOL alreadyConnected = NO;
                        for (TRPeerWire *pw in s.activePeerWires) {
                            if ([pw.peerItem.ip isEqualToString:candidate.ip] && pw.peerItem.port == candidate.port) {
                                alreadyConnected = YES;
                                break;
                            }
                        }
                        if (!alreadyConnected) {
                            TRPeerWire *wire = [[TRPeerWire alloc] initWithPeerItem:candidate torrent:t myPeerId:[TRTrackerClient sharedClient].peerId];
                            wire.delegate = s;
                            [s.activePeerWires addObject:wire];
                            [wire connect];
                        }
                    }
                }
            }
        } else if (t.state != TRTorrentStateDownloading) {
            t.downloadSpeed = 0.0;
            t.uploadSpeed = 0.0;
        }
    }

    _totalDownloadSpeed = dlTotal;
    _totalUploadSpeed = ulTotal;

    [[NSNotificationCenter defaultCenter] postNotificationName:TRTorrentStatusDidChangeNotification object:nil];
}

- (NSString *)stateFilePath
{
    NSString *base = [TRSettings sharedSettings].downloadPath;
    return [base stringByAppendingPathComponent:@"torrents.plist"];
}

- (void)saveState
{
    NSMutableArray *arr = [NSMutableArray arrayWithCapacity:_torrents.count];
    for (TRTorrent *t in _torrents) {
        [arr addObject:[t dictionaryRepresentation]];
    }
    [arr writeToFile:[self stateFilePath] atomically:YES];
}

- (void)loadState
{
    NSString *path = [self stateFilePath];
    NSArray *arr = [NSArray arrayWithContentsOfFile:path];
    if ([arr isKindOfClass:[NSArray class]]) {
        for (NSDictionary *dict in arr) {
            if ([dict isKindOfClass:[NSDictionary class]]) {
                TRTorrent *t = [[TRTorrent alloc] initWithDictionary:dict error:nil];
                if (t) {
                    [_torrents addObject:t];
                    if (!t.hasMetadata && t.magnetURI.length) {
                        [self fetchMetadataForTorrent:t completion:nil];
                    }
                    if (t.state == TRTorrentStateDownloading) {
                        [self startTorrent:t];
                    }
                }
            }
        }
    }
}

@end
