#import "OGWebSocket.h"
#import "TNTLSSocket.h"
#import "TNSettings.h"
#import "TNUtils.h"
#import "OGCommon.h"
#import <CommonCrypto/CommonDigest.h>
#import <Security/Security.h>

@interface OGWebSocket ()
@property (nonatomic, strong) NSURL *url;
@property (nonatomic, strong) NSArray *orderedHeaderPairs;
@property (nonatomic) BOOL offerDeflate;
@property (nonatomic, weak) id<OGWebSocketDelegate> delegate;
@property (nonatomic, strong) TNTLSSocket *socket;
@property (nonatomic, strong) NSLock *writeLock;
@property (nonatomic, readwrite) BOOL isOpen;
@property (nonatomic, readwrite) BOOL serverNegotiatedDeflate;
@property (nonatomic) BOOL closed;
@property (nonatomic, copy, readwrite) NSString *connectedHost;
@property (nonatomic, strong) OGWebSocket *selfRetain;
@end

@implementation OGWebSocket

- (instancetype)initWithURL:(NSURL *)url
         orderedHeaderPairs:(NSArray *)orderedHeaderPairs
               offerDeflate:(BOOL)offerDeflate
                   delegate:(id<OGWebSocketDelegate>)delegate
{
    if ((self = [super init])) {
        _url = url;
        _orderedHeaderPairs = orderedHeaderPairs;
        _offerDeflate = offerDeflate;
        _delegate = delegate;
        _writeLock = [[NSLock alloc] init];
    }
    return self;
}

- (void)open
{
    self.selfRetain = self;
    [NSThread detachNewThreadSelector:@selector(run) toTarget:self withObject:nil];
}

- (int)port
{
    if (self.url.port) return [self.url.port intValue];
    return [[self.url.scheme lowercaseString] isEqualToString:@"ws"] ? 80 : 443;
}

- (void)run
{
    @autoreleasepool {
        NSError *error = nil;
        TNTLSSocket *s = [[TNTLSSocket alloc] init];
        s.plain = [[self.url.scheme lowercaseString] isEqualToString:@"ws"];
        if (![s connectToHost:self.url.host port:[self port] verify:[TNSettings verifyTLS]
             connectTimeoutMs:15000 readTimeoutMs:45000 error:&error]) {
            [self finishWithReason:[NSString stringWithFormat:@"connect failed: %@", error.localizedDescription ?: @"?"]];
            return;
        }
        self.socket = s;

        if (![self handshakeWithError:&error]) {
            [self.socket close];
            [self finishWithReason:[NSString stringWithFormat:@"handshake failed: %@", error.localizedDescription ?: @"?"]];
            return;
        }
        self.isOpen = YES;
        self.connectedHost = self.url.host;
        id<OGWebSocketDelegate> d = self.delegate;
        [d webSocketDidOpen:self];
        [self readLoop];
    }
}

- (void)finishWithReason:(NSString *)reason
{
    if (self.closed) { self.selfRetain = nil; return; }
    self.closed = YES;
    self.isOpen = NO;
    id<OGWebSocketDelegate> d = self.delegate;
    [d webSocket:self didCloseWithReason:reason];
    self.selfRetain = nil;
}

#pragma mark - Handshake

- (BOOL)handshakeWithError:(NSError **)error
{
    uint8_t nonce[16];
    if (SecRandomCopyBytes(kSecRandomDefault, sizeof(nonce), nonce) != 0) {
        for (int i = 0; i < 16; i++) nonce[i] = (uint8_t)arc4random_uniform(256);
    }
    NSString *key = [TNUtils base64Encode:[NSData dataWithBytes:nonce length:sizeof(nonce)]];
    NSString *path = self.url.path.length ? self.url.path : @"/";
    if (self.url.query.length) path = [NSString stringWithFormat:@"%@?%@", path, self.url.query];
    int port = [self port];
    BOOL defaultPort = (self.socket.plain && port == 80) || (!self.socket.plain && port == 443);

    NSMutableString *req = [NSMutableString string];
    [req appendFormat:@"GET %@ HTTP/1.1\r\n", path];
    [req appendFormat:@"Host: %@\r\n", defaultPort ? self.url.host : [NSString stringWithFormat:@"%@:%d", self.url.host, port]];
    for (NSArray *pair in self.orderedHeaderPairs) {
        if (![pair isKindOfClass:[NSArray class]] || pair.count < 2) continue;
        NSString *hName = [[pair objectAtIndex:0] description];
        NSString *hVal = [[pair objectAtIndex:1] description];
        NSString *lower = [hName lowercaseString];
        if ([lower isEqualToString:@"host"] || [lower isEqualToString:@"upgrade"] ||
            [lower isEqualToString:@"connection"] || [lower isEqualToString:@"sec-websocket-key"] ||
            [lower isEqualToString:@"sec-websocket-version"] || [lower isEqualToString:@"sec-websocket-extensions"] ||
            [lower isEqualToString:@"accept-encoding"]) {
            continue;
        }
        [req appendFormat:@"%@: %@\r\n", hName, hVal];
    }
    [req appendString:@"Upgrade: websocket\r\n"];
    [req appendString:@"Connection: Upgrade\r\n"];
    [req appendFormat:@"Sec-WebSocket-Key: %@\r\n", key];
    [req appendString:@"Sec-WebSocket-Version: 13\r\n"];
    if (self.offerDeflate) {
        [req appendString:@"Sec-WebSocket-Extensions: permessage-deflate\r\n"];
    }
    [req appendString:@"Accept-Encoding: gzip\r\n\r\n"];

    if (![self.socket writeData:[req dataUsingEncoding:NSUTF8StringEncoding] error:error]) return NO;

    NSMutableData *head = [NSMutableData data];
    uint8_t c;
    while (head.length < 16384) {
        NSInteger n = [self.socket readIntoBuffer:&c maxLength:1 error:error];
        if (n <= 0) {
            if (error && !*error) *error = OGMakeError(TNErrorConnectionLost, @"closed during handshake");
            return NO;
        }
        [head appendBytes:&c length:1];
        if (head.length >= 4 && memcmp((const uint8_t *)head.bytes + head.length - 4, "\r\n\r\n", 4) == 0) break;
    }
    NSString *response = [[NSString alloc] initWithData:head encoding:NSISOLatin1StringEncoding] ?: @"";
    NSArray *lines = [response componentsSeparatedByString:@"\r\n"];
    NSString *status = lines.firstObject ?: @"";
    if ([status rangeOfString:@" 101"].location == NSNotFound) {
        if (error) *error = OGMakeError(TNErrorBadResponse, [NSString stringWithFormat:@"HTTP %@", [TNUtils truncate:status to:80]]);
        return NO;
    }
    NSString *expected = [self acceptKeyFor:key];
    BOOL accepted = NO;
    for (NSString *line in lines) {
        NSRange colon = [line rangeOfString:@":"];
        if (colon.location == NSNotFound) continue;
        NSString *name = [[line substringToIndex:colon.location] lowercaseString];
        NSString *value = [[line substringFromIndex:colon.location + 1] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
        if ([name isEqualToString:@"sec-websocket-accept"] && [value isEqualToString:expected]) accepted = YES;
        if ([name isEqualToString:@"sec-websocket-extensions"] && value.length) {
            self.serverNegotiatedDeflate = YES;
        }
    }
    if (!accepted) {
        if (error) *error = OGMakeError(TNErrorBadResponse, @"bad Sec-WebSocket-Accept");
        return NO;
    }
    if (self.offerDeflate && self.serverNegotiatedDeflate) {
        if (error) *error = OGMakeError(TNErrorBadResponse, @"server negotiated permessage-deflate");
        return NO;
    }
    return YES;
}

- (NSString *)acceptKeyFor:(NSString *)key
{
    NSData *input = [[key stringByAppendingString:@"258EAFA5-E914-47DA-95CA-C5AB0DC85B11"] dataUsingEncoding:NSASCIIStringEncoding];
    uint8_t digest[CC_SHA1_DIGEST_LENGTH];
    CC_SHA1(input.bytes, (CC_LONG)input.length, digest);
    return [TNUtils base64Encode:[NSData dataWithBytes:digest length:sizeof(digest)]];
}

#pragma mark - Frames

- (BOOL)readFully:(uint8_t *)buffer length:(NSUInteger)length error:(NSError **)error
{
    NSUInteger got = 0;
    while (got < length) {
        NSInteger n = [self.socket readIntoBuffer:buffer + got maxLength:length - got error:error];
        if (n <= 0) {
            if (error && !*error) *error = OGMakeError(TNErrorConnectionLost, @"closed");
            return NO;
        }
        got += (NSUInteger)n;
    }
    return YES;
}

- (void)readLoop
{
    NSMutableData *message = nil;
    uint8_t messageOpcode = 0;
    while (!self.closed) {
        @autoreleasepool {
            NSError *error = nil;
            uint8_t h[2];
            if (![self readFully:h length:2 error:&error]) {
                // Read timeout on an idle socket is not fatal if still connected, retry or close
                [self finishWithReason:error.localizedDescription ?: @"closed"];
                return;
            }
            BOOL fin = (h[0] & 0x80) != 0;
            uint8_t opcode = h[0] & 0x0f;
            BOOL masked = (h[1] & 0x80) != 0;
            uint64_t length = h[1] & 0x7f;
            if (length == 126) {
                uint8_t ext[2];
                if (![self readFully:ext length:2 error:&error]) { [self finishWithReason:@"closed"]; return; }
                length = ((uint64_t)ext[0] << 8) | ext[1];
            } else if (length == 127) {
                uint8_t ext[8];
                if (![self readFully:ext length:8 error:&error]) { [self finishWithReason:@"closed"]; return; }
                length = 0;
                for (int i = 0; i < 8; i++) length = (length << 8) | ext[i];
            }
            uint8_t mask[4] = { 0, 0, 0, 0 };
            if (masked && ![self readFully:mask length:4 error:&error]) { [self finishWithReason:@"closed"]; return; }
            if (length > 1024 * 1024) { [self finishWithReason:@"frame too large"]; return; }
            NSMutableData *payload = [NSMutableData dataWithLength:(NSUInteger)length];
            if (length && ![self readFully:payload.mutableBytes length:(NSUInteger)length error:&error]) {
                [self finishWithReason:error.localizedDescription ?: @"closed"];
                return;
            }
            if (masked) {
                uint8_t *p = payload.mutableBytes;
                for (NSUInteger i = 0; i < payload.length; i++) p[i] ^= mask[i & 3];
            }
            switch (opcode) {
                case 0x0:
                    if (!message) break;
                    [message appendData:payload];
                    if (fin) { [self deliver:message opcode:messageOpcode]; message = nil; }
                    break;
                case 0x1:
                case 0x2:
                    if (fin) { [self deliver:payload opcode:opcode]; }
                    else { message = payload; messageOpcode = opcode; }
                    break;
                case 0x8: {
                    NSString *reason = payload.length >= 2 ? [NSString stringWithFormat:@"close %d", (((const uint8_t *)payload.bytes)[0] << 8) | ((const uint8_t *)payload.bytes)[1]] : @"close";
                    [self sendFrameOpcode:0x8 payload:payload];
                    [self.socket close];
                    [self finishWithReason:reason];
                    return;
                }
                case 0x9:
                    [self sendFrameOpcode:0xA payload:payload];
                    break;
                case 0xA:
                    break;
                default:
                    break;
            }
        }
    }
}

- (void)deliver:(NSData *)payload opcode:(uint8_t)opcode
{
    id<OGWebSocketDelegate> d = self.delegate;
    if (opcode == 0x1) {
        NSString *text = [[NSString alloc] initWithData:payload encoding:NSUTF8StringEncoding];
        if (text) [d webSocket:self didReceiveText:text];
    } else {
        [d webSocket:self didReceiveData:payload];
    }
}

- (BOOL)sendFrameOpcode:(uint8_t)opcode payload:(NSData *)payload
{
    if (!self.socket.isConnected) return NO;
    NSMutableData *frame = [NSMutableData dataWithCapacity:payload.length + 14];
    uint8_t h0 = 0x80 | opcode;
    [frame appendBytes:&h0 length:1];
    NSUInteger len = payload.length;
    if (len < 126) {
        uint8_t b = 0x80 | (uint8_t)len;
        [frame appendBytes:&b length:1];
    } else if (len < 65536) {
        uint8_t b[3] = { 0x80 | 126, (uint8_t)(len >> 8), (uint8_t)len };
        [frame appendBytes:b length:3];
    } else {
        uint8_t b[9] = { 0x80 | 127, 0, 0, 0, 0, (uint8_t)(len >> 24), (uint8_t)(len >> 16), (uint8_t)(len >> 8), (uint8_t)len };
        [frame appendBytes:b length:9];
    }
    uint8_t mask[4];
    if (SecRandomCopyBytes(kSecRandomDefault, 4, mask) != 0) { uint32_t r = arc4random(); memcpy(mask, &r, 4); }
    [frame appendBytes:mask length:4];
    const uint8_t *src = payload.bytes;
    NSMutableData *masked = [NSMutableData dataWithLength:len];
    uint8_t *dst = masked.mutableBytes;
    for (NSUInteger i = 0; i < len; i++) dst[i] = src[i] ^ mask[i & 3];
    [frame appendData:masked];
    [self.writeLock lock];
    NSError *error = nil;
    BOOL ok = [self.socket writeData:frame error:&error];
    [self.writeLock unlock];
    if (!ok) OGLog(@"WebSocket write failed: %@", error.localizedDescription);
    return ok;
}

- (BOOL)sendText:(NSString *)text
{
    return [self sendFrameOpcode:0x1 payload:[text dataUsingEncoding:NSUTF8StringEncoding] ?: [NSData data]];
}

- (BOOL)sendData:(NSData *)data
{
    return [self sendFrameOpcode:0x2 payload:data ?: [NSData data]];
}

- (BOOL)sendPing
{
    return [self sendFrameOpcode:0x9 payload:[NSData data]];
}

- (void)close
{
    if (self.closed) return;
    uint8_t code[2] = { 0x03, 0xe8 };
    [self sendFrameOpcode:0x8 payload:[NSData dataWithBytes:code length:2]];
    self.closed = YES;
    self.isOpen = NO;
    [self.socket cancel];
    [self.socket close];
    self.selfRetain = nil;
}

@end
