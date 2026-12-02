#import "PCCaptureServer.h"
#import "PCCommon.h"
#import "PCSettings.h"
#import "PCCaptureStore.h"
#import "PCRequestRecord.h"
#include "PCSocketIO.h"
#include "PCChunkedRequest.h"
#import <AudioToolbox/AudioToolbox.h>
#import <AVFoundation/AVFoundation.h>

#include <sys/types.h>
#include <sys/socket.h>
#include <netinet/in.h>
#include <netinet/tcp.h>
#include <arpa/inet.h>
#include <netdb.h>
#include <unistd.h>
#include <fcntl.h>
#include <poll.h>
#include <errno.h>
#include <string.h>

static NSString *PCTLSVersionString(uint8_t major, uint8_t minor)
{
    if (major == 3 && minor == 0) return @"SSL 3.0 (0x0300)";
    if (major == 3 && minor == 1) return @"TLS 1.0 (0x0301)";
    if (major == 3 && minor == 2) return @"TLS 1.1 (0x0302)";
    if (major == 3 && minor == 3) return @"TLS 1.2 (0x0303)";
    if (major == 3 && minor == 4) return @"TLS 1.3 (0x0304)";
    return [NSString stringWithFormat:@"TLS 0x%02x%02x", major, minor];
}

static void PCRememberUploadBytes(const void *bytes, size_t length, void *context)
{
    NSMutableData *preview = (__bridge NSMutableData *)context;
    const NSUInteger limit = 256 * 1024;
    if (preview.length < limit) [preview appendBytes:bytes length:MIN(length, limit - preview.length)];
}

BOOL PCParseTLSClientHello(const uint8_t *bytes, size_t len,
                           NSString **outSNI, NSString **outVersion, NSString **outCiphers)
{
    if (!bytes || len < 43) return NO;
    // TLS Record: ContentType 0x16 (Handshake), Version (3, x), Length (2B)
    if (bytes[0] != 0x16 || bytes[1] != 0x03) return NO;
    size_t recLen = ((size_t)bytes[3] << 8) | bytes[4];
    size_t pos = 5;
    if (pos + 4 > len || bytes[pos] != 0x01 /* ClientHello */) return NO;
    pos += 4; // handshake type (1B) + length (3B)
    if (pos + 34 > len) return NO;

    uint8_t vMaj = bytes[pos];
    uint8_t vMin = bytes[pos + 1];
    if (outVersion) *outVersion = PCTLSVersionString(vMaj, vMin);
    pos += 2 + 32; // client_version (2B) + random (32B)

    if (pos + 1 > len) return YES;
    size_t sessIdLen = bytes[pos];
    pos += 1 + sessIdLen;

    if (pos + 2 > len) return YES;
    size_t cipherSuitesLen = ((size_t)bytes[pos] << 8) | bytes[pos + 1];
    if (outCiphers) {
        *outCiphers = [NSString stringWithFormat:@"%lu cipher suites", (unsigned long)(cipherSuitesLen / 2)];
    }
    pos += 2 + cipherSuitesLen;

    if (pos + 1 > len) return YES;
    size_t compMethodsLen = bytes[pos];
    pos += 1 + compMethodsLen;

    if (pos + 2 > len) return YES;
    size_t extTotalLen = ((size_t)bytes[pos] << 8) | bytes[pos + 1];
    pos += 2;
    size_t extEnd = pos + extTotalLen;
    if (extEnd > len) extEnd = len;

    while (pos + 4 <= extEnd) {
        uint16_t extType = ((uint16_t)bytes[pos] << 8) | bytes[pos + 1];
        uint16_t extLen = ((uint16_t)bytes[pos + 2] << 8) | bytes[pos + 3];
        pos += 4;
        if (pos + extLen > extEnd) break;
        if (extType == 0x0000 /* server_name */ && extLen >= 5) {
            size_t sniPos = pos + 2; // skip server_name_list_length
            while (sniPos + 3 <= pos + extLen) {
                uint8_t nameType = bytes[sniPos];
                uint16_t nameLen = ((uint16_t)bytes[sniPos + 1] << 8) | bytes[sniPos + 2];
                sniPos += 3;
                if (sniPos + nameLen > pos + extLen) break;
                if (nameType == 0 /* host_name */ && nameLen > 0) {
                    NSString *sni = [[NSString alloc] initWithBytes:bytes + sniPos length:nameLen encoding:NSASCIIStringEncoding];
                    if (sni.length && outSNI) *outSNI = sni;
                    return YES;
                }
                sniPos += nameLen;
            }
        }
        pos += extLen;
    }
    (void)recLen;
    return YES;
}

static void PCSilentAudioCallback(void *inUserData, AudioQueueRef inAQ, AudioQueueBufferRef inBuffer)
{
    memset(inBuffer->mAudioData, 0, inBuffer->mAudioDataBytesCapacity);
    inBuffer->mAudioDataByteSize = inBuffer->mAudioDataBytesCapacity;
    AudioQueueEnqueueBuffer(inAQ, inBuffer, 0, NULL);
}

@implementation PCCaptureServer {
    volatile BOOL _running;
    int _udpCollectorFd;
    int _tcpCollectorFd;
    int _proxyListenFd;
    NSInteger _activeProxyPort;
    NSInteger _activeCollectorPort;
    dispatch_source_t _spoolTimer;
    AudioQueueRef _audioQueue;
    AudioQueueBufferRef _audioBuffers[3];
    UIBackgroundTaskIdentifier _bgTask;
}

+ (instancetype)sharedServer
{
    static PCCaptureServer *shared = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        shared = [[PCCaptureServer alloc] init];
    });
    return shared;
}

- (instancetype)init
{
    self = [super init];
    if (self) {
        _udpCollectorFd = -1;
        _tcpCollectorFd = -1;
        _proxyListenFd = -1;
        _bgTask = UIBackgroundTaskInvalid;
        [[NSNotificationCenter defaultCenter] addObserver:self
                                                 selector:@selector(onAppDidEnterBackground:)
                                                     name:UIApplicationDidEnterBackgroundNotification
                                                   object:nil];
    }
    return self;
}

- (BOOL)isRunning { return _running; }
- (NSInteger)activeProxyPort { return _activeProxyPort; }
- (NSInteger)activeCollectorPort { return _activeCollectorPort; }

- (void)onAppDidEnterBackground:(NSNotification *)note
{
    if (!_running) return;
    UIApplication *app = [UIApplication sharedApplication];
    if (_bgTask == UIBackgroundTaskInvalid) {
        _bgTask = [app beginBackgroundTaskWithExpirationHandler:^{
            if (_bgTask != UIBackgroundTaskInvalid) {
                [app endBackgroundTask:_bgTask];
                _bgTask = UIBackgroundTaskInvalid;
            }
        }];
    }
}

- (void)startSilentAudioIfNeeded
{
    if (![PCSettings sharedSettings].backgroundKeepAlive) {
        [self stopSilentAudio];
        return;
    }
    if (_audioQueue != NULL) return;

    @try {
        AVAudioSession *session = [AVAudioSession sharedInstance];
        [session setCategory:AVAudioSessionCategoryPlayback error:NULL];
        [session setActive:YES error:NULL];
    } @catch (NSException *e) {}

    AudioStreamBasicDescription fmt;
    memset(&fmt, 0, sizeof(fmt));
    fmt.mSampleRate = 8000.0;
    fmt.mFormatID = kAudioFormatLinearPCM;
    fmt.mFormatFlags = kLinearPCMFormatFlagIsSignedInteger | kLinearPCMFormatFlagIsPacked;
    fmt.mBytesPerPacket = 2;
    fmt.mFramesPerPacket = 1;
    fmt.mBytesPerFrame = 2;
    fmt.mChannelsPerFrame = 1;
    fmt.mBitsPerChannel = 16;

    if (AudioQueueNewOutput(&fmt, PCSilentAudioCallback, NULL, NULL, NULL, 0, &_audioQueue) == noErr && _audioQueue) {
        AudioQueueSetParameter(_audioQueue, kAudioQueueParam_Volume, 0.0f);
        for (int i = 0; i < 3; i++) {
            if (AudioQueueAllocateBuffer(_audioQueue, 4000, &_audioBuffers[i]) == noErr) {
                PCSilentAudioCallback(NULL, _audioQueue, _audioBuffers[i]);
            }
        }
        AudioQueueStart(_audioQueue, NULL);
    }
}

- (void)stopSilentAudio
{
    if (_audioQueue != NULL) {
        AudioQueueStop(_audioQueue, true);
        AudioQueueDispose(_audioQueue, true);
        _audioQueue = NULL;
    }
}

- (void)syncWithSettings
{
    PCSettings *s = [PCSettings sharedSettings];
    if (s.captureEnabled) {
        if (!_running) [self startCapture];
        else [self startSilentAudioIfNeeded];
    } else {
        if (_running) [self stopCapture];
    }
}

- (void)startCapture
{
    if (_running) return;
    _running = YES;
    PCSettings *s = [PCSettings sharedSettings];
    s.captureEnabled = YES;
    [s save];

    _activeCollectorPort = s.collectorPort > 0 ? s.collectorPort : 28765;
    _activeProxyPort = s.proxyPort > 0 ? s.proxyPort : 8888;

    [self startCollectorOnPort:(int)_activeCollectorPort];
    if (s.proxyEnabled) {
        [self startProxyOnPort:(int)_activeProxyPort];
    }
    [self startSilentAudioIfNeeded];

    if (!_spoolTimer) {
        _spoolTimer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0,
                                             dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_LOW, 0));
        dispatch_source_set_timer(_spoolTimer, dispatch_time(DISPATCH_TIME_NOW, 0), 1200000000ull, 200000000ull);
        dispatch_source_set_event_handler(_spoolTimer, ^{
            [[PCCaptureStore sharedStore] ingestSpoolFile];
        });
        dispatch_resume(_spoolTimer);
    }

    PCMain(^{
        [[NSNotificationCenter defaultCenter] postNotificationName:PCCaptureStateDidChangeNotification object:self];
    });
}

- (void)stopCapture
{
    _running = NO;
    PCSettings *s = [PCSettings sharedSettings];
    s.captureEnabled = NO;
    [s save];

    if (_udpCollectorFd >= 0) { close(_udpCollectorFd); _udpCollectorFd = -1; }
    if (_tcpCollectorFd >= 0) { close(_tcpCollectorFd); _tcpCollectorFd = -1; }
    if (_proxyListenFd >= 0) { close(_proxyListenFd); _proxyListenFd = -1; }
    if (_spoolTimer) {
        dispatch_source_cancel(_spoolTimer);
        _spoolTimer = nil;
    }
    [self stopSilentAudio];
    [[PCCaptureStore sharedStore] saveToDisk];

    PCMain(^{
        [[NSNotificationCenter defaultCenter] postNotificationName:PCCaptureStateDidChangeNotification object:self];
    });
}

#pragma mark - Loopback Hook Collector (127.0.0.1:28765)

- (void)startCollectorOnPort:(int)port
{
    // 1. UDP Collector
    int ufd = socket(AF_INET, SOCK_DGRAM, IPPROTO_UDP);
    if (ufd >= 0) {
        int one = 1;
        setsockopt(ufd, SOL_SOCKET, SO_REUSEADDR, &one, sizeof(one));
        struct sockaddr_in addr;
        memset(&addr, 0, sizeof(addr));
        addr.sin_family = AF_INET;
        addr.sin_port = htons((uint16_t)port);
        addr.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
        if (bind(ufd, (struct sockaddr *)&addr, sizeof(addr)) == 0) {
            _udpCollectorFd = ufd;
            dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
                uint8_t *buf = (uint8_t *)malloc(65536);
                while (self->_running && self->_udpCollectorFd == ufd && buf) {
                    ssize_t n = recvfrom(ufd, buf, 65535, 0, NULL, NULL);
                    if (n <= 0) {
                        if (errno == EINTR) continue;
                        break;
                    }
                    NSData *d = [NSData dataWithBytes:buf length:(NSUInteger)n];
                    NSDictionary *dict = [NSJSONSerialization JSONObjectWithData:d options:0 error:NULL];
                    if ([dict isKindOfClass:[NSDictionary class]]) {
                        [[PCCaptureStore sharedStore] ingestJSONDictionary:dict];
                    }
                }
                free(buf);
            });
        } else {
            close(ufd);
        }
    }

    // 2. TCP Collector (for larger POST/Response bodies > 64KB)
    int tfd = socket(AF_INET, SOCK_STREAM, IPPROTO_TCP);
    if (tfd >= 0) {
        int one = 1;
        setsockopt(tfd, SOL_SOCKET, SO_REUSEADDR, &one, sizeof(one));
        struct sockaddr_in addr;
        memset(&addr, 0, sizeof(addr));
        addr.sin_family = AF_INET;
        addr.sin_port = htons((uint16_t)port);
        addr.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
        if (bind(tfd, (struct sockaddr *)&addr, sizeof(addr)) == 0 && listen(tfd, 16) == 0) {
            _tcpCollectorFd = tfd;
            dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
                while (self->_running && self->_tcpCollectorFd == tfd) {
                    int client = accept(tfd, NULL, NULL);
                    if (client < 0) {
                        if (errno == EINTR) continue;
                        break;
                    }
                    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
                        NSMutableData *acc = [NSMutableData dataWithLength:PC_CAPTURE_MAX_BYTES];
                        ssize_t count = PCSocketReadToEOF(client, acc.mutableBytes, acc.length, 2000);
                        close(client);
                        if (count > 0) {
                            [acc setLength:(NSUInteger)count];
                            NSDictionary *dict = [NSJSONSerialization JSONObjectWithData:acc options:0 error:NULL];
                            if ([dict isKindOfClass:[NSDictionary class]]) {
                                [[PCCaptureStore sharedStore] ingestJSONDictionary:dict];
                            }
                        }
                    });
                }
            });
        } else {
            close(tfd);
        }
    }
}

#pragma mark - Local HTTP & HTTPS CONNECT Proxy Server (0.0.0.0:8888)

static int PCConnectUpstream(NSString *host, int port)
{
    struct addrinfo hints, *res = NULL;
    memset(&hints, 0, sizeof(hints));
    hints.ai_family = AF_UNSPEC;
    hints.ai_socktype = SOCK_STREAM;
    hints.ai_protocol = IPPROTO_TCP;
    char portStr[16];
    snprintf(portStr, sizeof(portStr), "%d", port);
    if (getaddrinfo([host UTF8String], portStr, &hints, &res) != 0 || !res) return -1;

    int fd = -1;
    for (struct addrinfo *ai = res; ai != NULL; ai = ai->ai_next) {
        fd = socket(ai->ai_family, ai->ai_socktype, ai->ai_protocol);
        if (fd < 0) continue;
        int one = 1;
        setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &one, sizeof(one));
        int flags = fcntl(fd, F_GETFL, 0);
        fcntl(fd, F_SETFL, flags | O_NONBLOCK);
        int rc = connect(fd, ai->ai_addr, ai->ai_addrlen);
        if (rc == 0) {
            fcntl(fd, F_SETFL, flags);
            break;
        }
        if (errno == EINPROGRESS) {
            struct pollfd pfd = { fd, POLLOUT, 0 };
            if (poll(&pfd, 1, 10000) > 0) {
                int soerr = 0;
                socklen_t slen = sizeof(soerr);
                getsockopt(fd, SOL_SOCKET, SO_ERROR, &soerr, &slen);
                if (soerr == 0) {
                    fcntl(fd, F_SETFL, flags);
                    break;
                }
            }
        }
        close(fd);
        fd = -1;
    }
    freeaddrinfo(res);
    return fd;
}

- (void)startProxyOnPort:(int)port
{
    int lfd = socket(AF_INET, SOCK_STREAM, IPPROTO_TCP);
    if (lfd < 0) return;
    int one = 1;
    setsockopt(lfd, SOL_SOCKET, SO_REUSEADDR, &one, sizeof(one));
    struct sockaddr_in addr;
    memset(&addr, 0, sizeof(addr));
    addr.sin_family = AF_INET;
    addr.sin_port = htons((uint16_t)port);
    addr.sin_addr.s_addr = htonl(INADDR_ANY);
    if (bind(lfd, (struct sockaddr *)&addr, sizeof(addr)) != 0 || listen(lfd, 32) != 0) {
        close(lfd);
        return;
    }
    _proxyListenFd = lfd;
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        while (self->_running && self->_proxyListenFd == lfd) {
            int clientFd = accept(lfd, NULL, NULL);
            if (clientFd < 0) {
                if (errno == EINTR) continue;
                break;
            }
            dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
                [self handleProxyClient:clientFd];
            });
        }
    });
}

- (void)handleProxyClient:(int)clientFd
{
    int one = 1;
    setsockopt(clientFd, SOL_SOCKET, SO_NOSIGPIPE, &one, sizeof(one));
    struct timeval tv = { 20, 0 };
    setsockopt(clientFd, SOL_SOCKET, SO_RCVTIMEO, &tv, sizeof(tv));
    setsockopt(clientFd, SOL_SOCKET, SO_SNDTIMEO, &tv, sizeof(tv));

    NSMutableData *buf = [NSMutableData data];
    uint8_t tmp[8192];
    NSUInteger headerEnd = NSNotFound;
    while (headerEnd == NSNotFound && buf.length < 65536) {
        ssize_t n = recv(clientFd, tmp, sizeof(tmp), 0);
        if (n <= 0) break;
        [buf appendBytes:tmp length:(NSUInteger)n];
        const uint8_t *b = (const uint8_t *)buf.bytes;
        for (NSUInteger i = 0; i + 3 < buf.length; i++) {
            if (b[i] == '\r' && b[i + 1] == '\n' && b[i + 2] == '\r' && b[i + 3] == '\n') {
                headerEnd = i;
                break;
            }
        }
    }
    if (headerEnd == NSNotFound) {
        close(clientFd);
        return;
    }

    NSTimeInterval tStart = [[NSDate date] timeIntervalSince1970];
    NSString *headStr = [[NSString alloc] initWithBytes:buf.bytes length:headerEnd encoding:NSISOLatin1StringEncoding] ?: @"";
    NSArray *lines = [headStr componentsSeparatedByString:@"\r\n"];
    if (lines.count == 0) { close(clientFd); return; }

    NSArray *reqLineParts = [lines[0] componentsSeparatedByString:@" "];
    if (reqLineParts.count < 2) { close(clientFd); return; }
    NSString *method = reqLineParts[0];
    NSString *target = reqLineParts[1];

    NSMutableDictionary *headers = [NSMutableDictionary dictionary];
    uint64_t contentLen = 0;
    BOOL hasContentLength = NO, expectsContinue = NO, invalidFraming = NO;
    NSMutableArray *transferCodings = [NSMutableArray array];
    for (NSUInteger i = 1; i < lines.count; i++) {
        NSString *line = lines[i];
        NSRange colon = [line rangeOfString:@":"];
        if (colon.location == NSNotFound) continue;
        NSString *k = [[line substringToIndex:colon.location] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
        NSString *v = [[line substringFromIndex:colon.location + 1] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
        headers[k] = v;
        if ([[k lowercaseString] isEqualToString:@"content-length"]) {
            uint64_t parsedLength = 0;
            if (!PCRequestLength([v UTF8String], &parsedLength) || (hasContentLength && contentLen != parsedLength)) invalidFraming = YES;
            contentLen = parsedLength; hasContentLength = YES;
        }
        if ([[k lowercaseString] isEqualToString:@"transfer-encoding"]) [transferCodings addObject:v];
        if ([[k lowercaseString] isEqualToString:@"expect"] && [[v lowercaseString] isEqualToString:@"100-continue"]) expectsContinue = YES;
    }

    NSString *transferEncoding = [transferCodings componentsJoinedByString:@", "];
    NSArray *encodings = [transferEncoding componentsSeparatedByString:@","];
    BOOL chunkedUpload = transferCodings.count &&
        [[[[encodings lastObject] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]] lowercaseString] isEqualToString:@"chunked"];
    if (transferCodings.count && !chunkedUpload) invalidFraming = YES;
    for (NSUInteger i = 0; i + 1 < encodings.count; i++) {
        NSString *coding = [[encodings[i] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]] lowercaseString];
        if (!coding.length || [coding isEqualToString:@"chunked"]) invalidFraming = YES;
    }
    if (invalidFraming) {
        const char *reply = "HTTP/1.1 400 Bad Request\r\nContent-Length: 0\r\nConnection: close\r\n\r\n";
        PCSocketSendAll(clientFd, reply, strlen(reply), 20000);
        close(clientFd);
        return;
    }

    NSString *ua = headers[@"User-Agent"] ?: headers[@"user-agent"] ?: @"Proxy Client";
    NSString *appName = @"Wi-Fi Proxy";
    NSRange slash = [ua rangeOfString:@"/"];
    if (slash.location != NSNotFound && slash.location < 24) {
        appName = [ua substringToIndex:slash.location];
    }

    // Case 1: HTTPS CONNECT tunnel
    if ([[method uppercaseString] isEqualToString:@"CONNECT"]) {
        NSString *host = target;
        int port = 443;
        NSRange colon = [target rangeOfString:@":"];
        if (colon.location != NSNotFound) {
            host = [target substringToIndex:colon.location];
            port = [[target substringFromIndex:colon.location + 1] intValue];
            if (port <= 0) port = 443;
        }
        NSString *rewritten = [[PCSettings sharedSettings] rewrittenHostForHost:host];
        NSString *connectHost = rewritten.length ? rewritten : host;

        PCRequestRecord *rec = [[PCRequestRecord alloc] init];
        rec.timestamp = tStart;
        rec.appBundleId = @"proxy.https.tunnel";
        rec.appName = appName;
        rec.captureSource = @"HTTP Proxy (CONNECT)";
        rec.method = @"CONNECT";
        rec.scheme = @"https";
        rec.host = host;
        rec.port = port;
        rec.path = @"/";
        rec.url = [NSString stringWithFormat:@"https://%@:%d/", host, port];
        rec.requestHeaders = headers;

        int upFd = PCConnectUpstream(connectHost, port);
        if (upFd < 0) {
            const char *errResp = "HTTP/1.1 502 Bad Gateway\r\nConnection: close\r\n\r\n";
            PCSocketSendAll(clientFd, errResp, strlen(errResp), 20000);
            close(clientFd);
            rec.statusCode = 502;
            rec.errorText = [NSString stringWithFormat:@"Could not connect to %@:%d", connectHost, port];
            [[PCCaptureStore sharedStore] addOrUpdateRecord:rec];
            return;
        }

        const char *okResp = "HTTP/1.1 200 Connection Established\r\n\r\n";
        if (!PCSocketSendAll(clientFd, okResp, strlen(okResp), 20000)) {
            close(upFd);
            close(clientFd);
            return;
        }
        rec.statusCode = 200;
        [[PCCaptureStore sharedStore] addOrUpdateRecord:rec];

        BOOL inspectedHello = NO;
        long long totalSent = 0, totalRecv = 0;
        struct pollfd pfds[2];
        pfds[0].fd = clientFd; pfds[0].events = POLLIN;
        pfds[1].fd = upFd;     pfds[1].events = POLLIN;

        while (self->_running && poll(pfds, 2, 15000) > 0) {
            if (pfds[0].revents & (POLLIN | POLLHUP | POLLERR)) {
                ssize_t n = recv(clientFd, tmp, sizeof(tmp), 0);
                if (n <= 0) break;
                if (!inspectedHello) {
                    inspectedHello = YES;
                    NSString *sni = nil, *ver = nil, *ciphers = nil;
                    if (PCParseTLSClientHello(tmp, (size_t)n, &sni, &ver, &ciphers)) {
                        rec.tlsSNI = sni ?: host;
                        rec.tlsVersion = ver;
                        rec.cipherSuite = ciphers;
                    }
                }
                if (!PCSocketSendAll(upFd, tmp, (size_t)n, 20000)) break;
                totalSent += n;
            }
            if (pfds[1].revents & (POLLIN | POLLHUP | POLLERR)) {
                ssize_t n = recv(upFd, tmp, sizeof(tmp), 0);
                if (n <= 0) break;
                if (!PCSocketSendAll(clientFd, tmp, (size_t)n, 20000)) break;
                totalRecv += n;
            }
        }
        close(upFd);
        close(clientFd);
        rec.bytesSent = totalSent;
        rec.bytesReceived = totalRecv;
        rec.durationMs = (NSInteger)(([[NSDate date] timeIntervalSince1970] - tStart) * 1000.0);
        [[PCCaptureStore sharedStore] addOrUpdateRecord:rec];
        return;
    }

    // Case 2: Plain HTTP proxy request (GET, POST, PUT, DELETE...)
    NSData *initialBody = [buf subdataWithRange:NSMakeRange(headerEnd + 4, buf.length - (headerEnd + 4))];
    if (!chunkedUpload && (uint64_t)initialBody.length > contentLen)
        initialBody = [initialBody subdataWithRange:NSMakeRange(0, (NSUInteger)contentLen)];
    NSMutableData *reqBody = [NSMutableData data];
    if (!chunkedUpload) PCRememberUploadBytes(initialBody.bytes, initialBody.length, (__bridge void *)reqBody);

    NSString *fullURL = target;
    NSString *hostHeader = headers[@"Host"] ?: headers[@"host"] ?: @"localhost";
    if (![fullURL hasPrefix:@"http://"] && ![fullURL hasPrefix:@"https://"]) {
        fullURL = [NSString stringWithFormat:@"http://%@%@", hostHeader, [target hasPrefix:@"/"] ? target : [@"/" stringByAppendingString:target]];
    }
    NSURL *parsedURL = [NSURL URLWithString:fullURL];
    NSString *host = parsedURL.host ?: hostHeader;
    int port = parsedURL.port ? [parsedURL.port intValue] : 80;
    NSString *pathAndQuery = parsedURL.path.length ? parsedURL.path : @"/";
    if (parsedURL.query.length) pathAndQuery = [NSString stringWithFormat:@"%@?%@", pathAndQuery, parsedURL.query];

    NSString *rewritten = [[PCSettings sharedSettings] rewrittenHostForHost:host];
    NSString *connectHost = rewritten.length ? rewritten : host;

    PCRequestRecord *rec = [[PCRequestRecord alloc] init];
    rec.timestamp = tStart;
    rec.appBundleId = @"proxy.http.client";
    rec.appName = appName;
    rec.captureSource = @"HTTP Proxy";
    rec.method = method;
    rec.url = fullURL;
    rec.requestHeaders = headers;
    rec.requestBody = reqBody;
    rec.bytesSent = (long long)(headerEnd + 4);
    [rec populateURLComponents];

    int upFd = PCConnectUpstream(connectHost, port);
    if (upFd < 0) {
        const char *errResp = "HTTP/1.1 502 Bad Gateway\r\nConnection: close\r\n\r\n";
        PCSocketSendAll(clientFd, errResp, strlen(errResp), 20000);
        close(clientFd);
        rec.statusCode = 502;
        rec.errorText = [NSString stringWithFormat:@"Could not connect to %@:%d", connectHost, port];
        [[PCCaptureStore sharedStore] addOrUpdateRecord:rec];
        return;
    }

    NSMutableString *outReq = [NSMutableString stringWithFormat:@"%@ %@ HTTP/1.1\r\n", method, pathAndQuery];
    for (NSString *k in headers) {
        NSString *lk = [k lowercaseString];
        if ([lk isEqualToString:@"proxy-connection"] || [lk isEqualToString:@"connection"] ||
            [lk isEqualToString:@"content-length"] || [lk isEqualToString:@"transfer-encoding"] ||
            ((hasContentLength || chunkedUpload) && expectsContinue && [lk isEqualToString:@"expect"])) continue;
        [outReq appendFormat:@"%@: %@\r\n", k, headers[k]];
    }
    if (chunkedUpload) [outReq appendFormat:@"Transfer-Encoding: %@\r\n", transferEncoding];
    else if (hasContentLength) [outReq appendFormat:@"Content-Length: %llu\r\n", (unsigned long long)contentLen];
    [outReq appendString:@"Connection: close\r\n\r\n"];
    NSData *outHeadData = [outReq dataUsingEncoding:NSISOLatin1StringEncoding];
    if (!PCSocketSendAll(upFd, outHeadData.bytes, outHeadData.length, 20000)) {
        close(upFd);
        close(clientFd);
        rec.errorText = L(@"proxy_send_failed");
        [[PCCaptureStore sharedStore] addOrUpdateRecord:rec];
        return;
    }
    const char *continueReply = "HTTP/1.1 100 Continue\r\n\r\n";
    BOOL needsContinue = expectsContinue && (chunkedUpload || contentLen > initialBody.length);
    BOOL bodySent = !needsContinue || PCSocketSendAll(clientFd, continueReply, strlen(continueReply), 20000);
    uint64_t copied = 0, forwardedBody = 0;
    if (bodySent && chunkedUpload) {
        bodySent = PCSocketCopyChunked(clientFd, upFd, initialBody.bytes, initialBody.length, 20000,
                                      PCRememberUploadBytes, (__bridge void *)reqBody, &forwardedBody);
    } else if (bodySent) {
        bodySent = PCSocketSendAll(upFd, initialBody.bytes, initialBody.length, 20000);
        if (bodySent) {
            forwardedBody = initialBody.length;
            bodySent = PCSocketCopyExactly(clientFd, upFd, contentLen - initialBody.length, 20000,
                                          PCRememberUploadBytes, (__bridge void *)reqBody, &copied);
            forwardedBody += copied;
        }
    }
    rec.bytesSent = (long long)(headerEnd + 4 + forwardedBody);
    if (!bodySent) {
        close(upFd);
        close(clientFd);
        rec.errorText = L(@"proxy_upload_incomplete");
        [[PCCaptureStore sharedStore] addOrUpdateRecord:rec];
        return;
    }

    NSMutableData *respRaw = [NSMutableData data];
    long long responseBytes = 0;
    ssize_t rn;
    while ((rn = recv(upFd, tmp, sizeof(tmp), 0)) > 0) {
        responseBytes += rn;
        if (!PCSocketSendAll(clientFd, tmp, (size_t)rn, 20000)) break;
        if (respRaw.length < 128 * 1024) {
            [respRaw appendBytes:tmp length:MIN((NSUInteger)rn, 128 * 1024 - respRaw.length)];
        }
    }
    close(upFd);
    close(clientFd);

    rec.bytesReceived = responseBytes;
    rec.durationMs = (NSInteger)(([[NSDate date] timeIntervalSince1970] - tStart) * 1000.0);

    // Parse response status, headers, and body for inspector
    const uint8_t *rb = (const uint8_t *)respRaw.bytes;
    NSUInteger rEnd = NSNotFound;
    for (NSUInteger i = 0; i + 3 < respRaw.length; i++) {
        if (rb[i] == '\r' && rb[i + 1] == '\n' && rb[i + 2] == '\r' && rb[i + 3] == '\n') {
            rEnd = i; break;
        }
    }
    if (rEnd != NSNotFound) {
        NSString *rHead = [[NSString alloc] initWithBytes:rb length:rEnd encoding:NSISOLatin1StringEncoding] ?: @"";
        NSArray *rLines = [rHead componentsSeparatedByString:@"\r\n"];
        if (rLines.count > 0) {
            NSArray *sp = [rLines[0] componentsSeparatedByString:@" "];
            if (sp.count >= 2) rec.statusCode = [sp[1] integerValue];
        }
        NSMutableDictionary *rHdrs = [NSMutableDictionary dictionary];
        for (NSUInteger i = 1; i < rLines.count; i++) {
            NSString *l = rLines[i];
            NSRange c = [l rangeOfString:@":"];
            if (c.location != NSNotFound) {
                NSString *k = [[l substringToIndex:c.location] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
                NSString *v = [[l substringFromIndex:c.location + 1] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
                rHdrs[k] = v;
                if ([[k lowercaseString] isEqualToString:@"content-type"]) rec.mimeType = v;
            }
        }
        rec.responseHeaders = rHdrs;
        rec.responseBody = [respRaw subdataWithRange:NSMakeRange(rEnd + 4, respRaw.length - (rEnd + 4))];
    }
    [[PCCaptureStore sharedStore] addOrUpdateRecord:rec];
}

@end
