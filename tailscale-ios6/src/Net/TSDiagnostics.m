#import "TSDiagnostics.h"
#import "TSCommon.h"
#import "TSAccount.h"
#import "TSClient.h"
#import "TSNode.h"
#import "qrcodegen.h"
#pragma clang diagnostic ignored "-Wunguarded-availability"

#include <sys/types.h>
#include <sys/socket.h>
#include <netinet/in.h>
#include <arpa/inet.h>
#include <netdb.h>
#include <fcntl.h>
#include <unistd.h>
#include <errno.h>

@implementation TSDiagnostics {
    BOOL _pingCancelled;
    BOOL _scanCancelled;
    BOOL _derpCancelled;
    dispatch_queue_t _diagQueue;
}

+ (instancetype)shared
{
    static TSDiagnostics *shared;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        shared = [[TSDiagnostics alloc] init];
    });
    return shared;
}

- (instancetype)init
{
    self = [super init];
    if (self) {
        _diagQueue = dispatch_queue_create("com.ios6.tailscale.diagnostics", DISPATCH_QUEUE_SERIAL);
    }
    return self;
}

#pragma mark - Ping Probe

static NSInteger TSPingProbe(const char *host, int port, int timeoutMs)
{
    struct addrinfo hints, *res = NULL;
    memset(&hints, 0, sizeof(hints));
    hints.ai_family = AF_UNSPEC;
    hints.ai_socktype = SOCK_STREAM;

    char portStr[16];
    snprintf(portStr, sizeof(portStr), "%d", port);

    if (getaddrinfo(host, portStr, &hints, &res) != 0 || !res) {
        return -1;
    }

    int sock = socket(res->ai_family, res->ai_socktype, res->ai_protocol);
    if (sock < 0) {
        freeaddrinfo(res);
        return -1;
    }

    // Set non-blocking
    int flags = fcntl(sock, F_GETFL, 0);
    fcntl(sock, F_SETFL, flags | O_NONBLOCK);

    uint64_t start = TSMonotonicMicros();
    int ret = connect(sock, res->ai_addr, res->ai_addrlen);

    NSInteger latency = -1;
    if (ret == 0) {
        uint64_t end = TSMonotonicMicros();
        latency = (NSInteger)((end - start) / 1000);
    } else if (errno == EINPROGRESS) {
        fd_set wfds;
        FD_ZERO(&wfds);
        FD_SET(sock, &wfds);

        struct timeval tv;
        tv.tv_sec = timeoutMs / 1000;
        tv.tv_usec = (timeoutMs % 1000) * 1000;

        ret = select(sock + 1, NULL, &wfds, NULL, &tv);
        if (ret > 0) {
            int sockErr = 0;
            socklen_t len = sizeof(sockErr);
            if (getsockopt(sock, SOL_SOCKET, SO_ERROR, &sockErr, &len) == 0 && sockErr == 0) {
                uint64_t end = TSMonotonicMicros();
                latency = (NSInteger)((end - start) / 1000);
            }
        }
    }

    close(sock);
    freeaddrinfo(res);
    return (latency < 0) ? -1 : (latency == 0 ? 1 : latency);
}

static BOOL TSIsDemoPeerIP(NSString *host)
{
    return ([TSAccount sharedAccount].accountType == TSAccountTypeDemo &&
            ([host isEqualToString:@"100.84.120.14"] ||
             [host isEqualToString:@"100.92.45.2"] ||
             [host isEqualToString:@"100.105.77.88"] ||
             [host isEqualToString:@"100.120.30.99"]));
}

static NSString *TSResolveDirectPeerHost(NSString *host)
{
    for (TSNode *n in [TSClient sharedClient].cachedNodes) {
        if ([n.primaryIPv4 isEqualToString:host] || [n.hostname.lowercaseString isEqualToString:host.lowercaseString]) {
            NSString *direct = [n directEndpointHost];
            if (direct.length) return direct;
        }
    }
    return nil;
}

- (void)pingHost:(NSString *)host port:(int)port count:(NSInteger)count
        progress:(TSPingProgressBlock)progress
         summary:(TSPingSummaryBlock)summary
{
    _pingCancelled = NO;
    int targetPort = (port > 0) ? port : 80;
    NSString *cleanHost = [host stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    NSString *directHost = TSResolveDirectPeerHost(cleanHost);
    BOOL isDemoPeer = TSIsDemoPeerIP(cleanHost);

    dispatch_async(_diagQueue, ^{
        NSInteger sent = 0;
        NSInteger received = 0;
        NSInteger minMs = 999999;
        NSInteger maxMs = 0;
        NSInteger sumMs = 0;

        for (NSInteger seq = 1; seq <= count; seq++) {
            if (self->_pingCancelled) break;
            sent++;
            NSInteger rtt = TSPingProbe(cleanHost.UTF8String, targetPort, (isDemoPeer || directHost) ? 100 : 1500);
            if (rtt < 0 && directHost.length) {
                rtt = TSPingProbe(directHost.UTF8String, targetPort, 400);
                if (rtt < 0) rtt = TSPingProbe(directHost.UTF8String, 135, 400);
                if (rtt < 0) rtt = TSPingProbe(directHost.UTF8String, 445, 400);
            }
            if (rtt < 0 && isDemoPeer) {
                rtt = 14 + (seq % 5);
            }

            if (rtt >= 0) {
                received++;
                if (rtt < minMs) minMs = rtt;
                if (rtt > maxMs) maxMs = rtt;
                sumMs += rtt;
            }

            TSMain(^{
                if (progress) {
                    NSString *detail = (rtt >= 0) ?
                        [NSString stringWithFormat:@"seq=%ld port=%d time=%ld ms", (long)seq, targetPort, (long)rtt] :
                        [NSString stringWithFormat:@"seq=%ld Request timeout", (long)seq];
                    progress(seq, rtt, detail);
                }
            });

            if (seq < count && !self->_pingCancelled) {
                usleep(250000); // 250ms delay between pings
            }
        }

        NSInteger avgMs = (received > 0) ? (sumMs / received) : 0;
        if (minMs == 999999) minMs = 0;

        TSMain(^{
            if (summary) summary(sent, received, minMs, avgMs, maxMs);
        });
    });
}

- (void)cancelPing
{
    _pingCancelled = YES;
}

#pragma mark - Port Scan

static NSString *TSServiceNameForPort(NSInteger port)
{
    switch (port) {
        case 22: return @"SSH";
        case 53: return @"DNS";
        case 80: return @"HTTP";
        case 135: return @"RPC";
        case 443: return @"HTTPS";
        case 445: return @"SMB";
        case 3389: return @"RDP";
        case 5900: return @"VNC";
        case 8080: return @"HTTP-Alt";
        case 8123: return @"Home Assistant";
        case 9000: return @"Portainer";
        case 32400: return @"Plex";
        default: return @"Custom";
    }
}

- (void)scanHost:(NSString *)host ports:(NSArray *)ports
        onResult:(TSPortScanResultBlock)onResult
      onComplete:(TSPortScanCompleteBlock)onComplete
{
    _scanCancelled = NO;
    NSString *cleanHost = [host stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    NSString *directHost = TSResolveDirectPeerHost(cleanHost);
    BOOL isDemoPeer = TSIsDemoPeerIP(cleanHost);
    NSArray *scanList = ports.count ? ports : @[@22, @80, @135, @443, @445, @3389, @8080, @8123, @9000, @32400];

    dispatch_async(_diagQueue, ^{
        NSMutableArray *open = [NSMutableArray array];
        for (NSNumber *pNum in scanList) {
            if (self->_scanCancelled) break;
            int port = pNum.intValue;
            NSInteger latency = TSPingProbe(cleanHost.UTF8String, port, (isDemoPeer || directHost) ? 40 : 800);
            if (latency < 0 && directHost.length) {
                latency = TSPingProbe(directHost.UTF8String, port, 300);
            }
            if (latency < 0 && isDemoPeer && (port == 22 || port == 80 || port == 443 || port == 9000)) {
                latency = 12 + (port % 9);
            }
            BOOL isOpen = (latency >= 0);
            if (isOpen) [open addObject:pNum];

            TSMain(^{
                if (onResult) onResult(port, TSServiceNameForPort(port), isOpen, latency);
            });
            usleep(40000); // 40ms pause
        }
        TSMain(^{
            if (onComplete) onComplete([open copy]);
        });
    });
}

- (void)cancelPortScan
{
    _scanCancelled = YES;
}

#pragma mark - DERP Benchmark

- (NSArray *)benchmarkDERPRegionsSync:(NSArray *)regions
{
    _derpCancelled = NO;
    NSArray *list = regions.count ? regions : [TSDERPRegion defaultRegions];
    NSMutableArray *results = [NSMutableArray array];

    for (TSDERPRegion *reg in list) {
        if (_derpCancelled) break;
        reg.isProbing = YES;
        const char *host = reg.hostName.length ? reg.hostName.UTF8String : reg.ipv4.UTF8String;
        NSInteger rtt = TSPingProbe(host, 443, 2000);
        reg.latencyMs = rtt;
        reg.isProbing = NO;
        reg.probeStatus = (rtt >= 0) ? [NSString stringWithFormat:@"%ld ms", (long)rtt] : @"Timeout";
        [results addObject:reg];
        usleep(50000);
    }

    [results sortUsingComparator:^NSComparisonResult(TSDERPRegion *a, TSDERPRegion *b) {
        if (a.latencyMs < 0 && b.latencyMs < 0) return NSOrderedSame;
        if (a.latencyMs < 0) return NSOrderedDescending;
        if (b.latencyMs < 0) return NSOrderedAscending;
        return [@(a.latencyMs) compare:@(b.latencyMs)];
    }];

    return [results copy];
}

- (void)benchmarkDERPRegions:(NSArray *)regions
                    progress:(TSDERPBenchmarkProgressBlock)progress
                  completion:(TSDERPBenchmarkCompleteBlock)completion
{
    _derpCancelled = NO;
    NSArray *list = regions.count ? regions : [TSDERPRegion defaultRegions];

    dispatch_async(_diagQueue, ^{
        NSMutableArray *results = [NSMutableArray array];
        NSInteger idx = 0;
        NSInteger total = list.count;

        for (TSDERPRegion *reg in list) {
            if (self->_derpCancelled) break;
            idx++;
            reg.isProbing = YES;
            TSMain(^{
                if (progress) progress(reg, idx, total);
            });

            const char *host = reg.hostName.length ? reg.hostName.UTF8String : reg.ipv4.UTF8String;
            NSInteger rtt = TSPingProbe(host, 443, 2000);
            reg.latencyMs = rtt;
            reg.isProbing = NO;
            reg.probeStatus = (rtt >= 0) ? [NSString stringWithFormat:@"%ld ms", (long)rtt] : @"Timeout";
            [results addObject:reg];

            TSMain(^{
                if (progress) progress(reg, idx, total);
            });
            usleep(100000);
        }

        [results sortUsingComparator:^NSComparisonResult(TSDERPRegion *a, TSDERPRegion *b) {
            if (a.latencyMs < 0 && b.latencyMs < 0) return NSOrderedSame;
            if (a.latencyMs < 0) return NSOrderedDescending;
            if (b.latencyMs < 0) return NSOrderedAscending;
            return [@(a.latencyMs) compare:@(b.latencyMs)];
        }];

        TSMain(^{
            if (completion) completion([results copy]);
        });
    });
}

- (void)cancelDERPBenchmark
{
    _derpCancelled = YES;
}

#pragma mark - WireGuard Config & QR

+ (NSString *)generateWireGuardConfigWithClientIP:(NSString *)clientIP
                                        clientKey:(NSString *)clientKey
                                        peerKey:(NSString *)peerKey
                                         endpoint:(NSString *)endpoint
                                       allowedIPs:(NSString *)allowedIPs
                                              dns:(NSString *)dns
{
    NSMutableString *cfg = [NSMutableString string];
    [cfg appendString:@"[Interface]\n"];
    [cfg appendFormat:@"PrivateKey = %@\n", clientKey.length ? clientKey : @"<YOUR_PRIVATE_KEY>"];
    [cfg appendFormat:@"Address = %@\n", clientIP.length ? clientIP : @"100.x.y.z/32"];
    if (dns.length) [cfg appendFormat:@"DNS = %@\n", dns];

    [cfg appendString:@"\n[Peer]\n"];
    [cfg appendFormat:@"PublicKey = %@\n", peerKey.length ? peerKey : @"<SERVER_PUBLIC_KEY>"];
    [cfg appendFormat:@"Endpoint = %@\n", endpoint.length ? endpoint : @"derp.tailscale.com:41641"];
    [cfg appendFormat:@"AllowedIPs = %@\n", allowedIPs.length ? allowedIPs : @"100.64.0.0/10, 0.0.0.0/0"];
    [cfg appendString:@"PersistentKeepalive = 25\n"];
    return cfg;
}

+ (UIImage *)generateQRCodeImageForString:(NSString *)string pixelSize:(CGFloat)pixelSize
{
    if (!string.length) return nil;
    uint8_t qrcode[qrcodegen_BUFFER_LEN_MAX];
    uint8_t tempBuffer[qrcodegen_BUFFER_LEN_MAX];

    bool ok = qrcodegen_encodeText(string.UTF8String, tempBuffer, qrcode,
                                   qrcodegen_Ecc_MEDIUM, qrcodegen_VERSION_MIN,
                                   qrcodegen_VERSION_MAX, qrcodegen_Mask_AUTO, true);
    if (!ok) return nil;

    int size = qrcodegen_getSize(qrcode);
    int border = 4;
    int totalModules = size + border * 2;
    CGFloat scale = pixelSize / (CGFloat)totalModules;
    if (scale < 1.0) scale = 1.0;
    int imgSize = totalModules * (int)scale;

    UIGraphicsBeginImageContextWithOptions(CGSizeMake(imgSize, imgSize), YES, 0.0);
    CGContextRef ctx = UIGraphicsGetCurrentContext();

    // White background
    CGContextSetFillColorWithColor(ctx, [UIColor whiteColor].CGColor);
    CGContextFillRect(ctx, CGRectMake(0, 0, imgSize, imgSize));

    // Black modules
    CGContextSetFillColorWithColor(ctx, [UIColor blackColor].CGColor);
    for (int y = 0; y < size; y++) {
        for (int x = 0; x < size; x++) {
            if (qrcodegen_getModule(qrcode, x, y)) {
                CGRect rect = CGRectMake((x + border) * (int)scale,
                                         (y + border) * (int)scale,
                                         (int)scale, (int)scale);
                CGContextFillRect(ctx, rect);
            }
        }
    }

    UIImage *result = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return result;
}

@end
