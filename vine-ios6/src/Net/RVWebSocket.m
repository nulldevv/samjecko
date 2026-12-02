#import "RVWebSocket.h"

#import "RVCommon.h"
#import <CommonCrypto/CommonDigest.h>

@implementation RVBase64
+ (NSString *)encode:(NSData *)data {
 const unsigned char *b=data.bytes; const char *a="ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
 NSMutableString *s=[NSMutableString string];
 for(NSUInteger i=0;i<data.length;i+=3){ unsigned int n=(unsigned int)b[i]<<16;
 if(i+1<data.length)n|=(unsigned int)b[i+1]<<8; if(i+2<data.length)n|=b[i+2];
 [s appendFormat:@"%c%c%c%c",a[(n>>18)&63],a[(n>>12)&63],i+1<data.length?a[(n>>6)&63]:'=',i+2<data.length?a[n&63]:'=']; }
 return s;
}
@end

#include <stdlib.h>
#include <string.h>

static const NSUInteger RVWebSocketMaxFrame =
    8 * 1024 * 1024; // a cluster state with a long queue is a few hundred KB
static const NSUInteger RVWebSocketMaxHeader = 16 * 1024;

enum
{
    RVOpContinuation = 0x0,
    RVOpText = 0x1,
    RVOpBinary = 0x2,
    RVOpClose = 0x8,
    RVOpPing = 0x9,
    RVOpPong = 0xA,
};

@interface RVWebSocket ()
@property(nonatomic, strong) RVTLSSocket *socket;
@end

@implementation RVWebSocket
{
    NSMutableData *_incoming; // bytes received, not yet taken apart into frames
    NSMutableData *_message;  // the fragments of a message under way
    BOOL _messageIsText;
    NSLock *_writeLock;
}

- (instancetype)init
{
    if ((self = [super init]))
    {
        _incoming = [NSMutableData data];
        _writeLock = [[NSLock alloc] init];
    }
    return self;
}

#pragma mark - Connecting

- (BOOL)connectToURL:(NSURL *)url
              origin:(NSString *)origin
           userAgent:(NSString *)userAgent
              verify:(BOOL)verify
               error:(NSError **)error
{
    NSString *scheme = [url.scheme lowercaseString];
    BOOL secure = [scheme isEqualToString:@"wss"] || [scheme isEqualToString:@"https"];
    int port = url.port ? url.port.intValue : (secure ? 443 : 80);
    RVTLSSocket *socket = [[RVTLSSocket alloc] init];
    socket.plain = !secure;
    self.socket = socket;
    if (![socket connectToHost:url.host
                          port:port
                        verify:verify
              connectTimeoutMs:15000
                 readTimeoutMs:15000
                         error:error])
        return NO;

    uint8_t nonce[16];
    for (int i = 0; i < 16; i++)
        nonce[i] = (uint8_t)arc4random_uniform(256);
    NSString *key = [RVBase64 encode:[NSData dataWithBytes:nonce length:sizeof(nonce)]];
    // NSURL.path drops the final slash; Nostr relay requires the exact /cmsocket/ path.
    NSString *path = CFBridgingRelease(CFURLCopyPath((__bridge CFURLRef)url));
    if (!path.length)
        path = @"/";
    NSString *query = url.query.length ? [@"?" stringByAppendingString:url.query] : @"";
    BOOL defaultPort = (secure && port == 443) || (!secure && port == 80);
    NSString *host = defaultPort ? url.host : [NSString stringWithFormat:@"%@:%d", url.host, port];
    NSMutableString *request = [NSMutableString
        stringWithFormat:@"GET %@%@ HTTP/1.1\r\nHost: %@\r\nUpgrade: websocket\r\nConnection: Upgrade\r\n"
                          "Sec-WebSocket-Key: %@\r\nSec-WebSocket-Version: 13\r\n",
                         path, query, host, key];
    if (origin.length)
        [request appendFormat:@"Origin: %@\r\n", origin];
    if (userAgent.length)
        [request appendFormat:@"User-Agent: %@\r\n", userAgent];
    [request appendString:@"\r\n"];
    if (![socket writeData:[request dataUsingEncoding:NSUTF8StringEncoding] error:error])
        return NO;

    // the answer's header, up to the empty line; whatever follows it already belongs to the frames
    NSMutableData *header = [NSMutableData data];
    uint8_t chunk[2048];
    NSRange end = NSMakeRange(NSNotFound, 0);
    while (end.location == NSNotFound)
    {
        NSInteger n = [socket readIntoBuffer:chunk maxLength:sizeof(chunk) error:error];
        if (n <= 0)
        {
            if (n == 0 && error)
                *error = RVMakeError(RVErrorConnectionLost, @"Nostr relay closed the connection.");
            return NO;
        }
        [header appendBytes:chunk length:(NSUInteger)n];
        if (header.length > RVWebSocketMaxHeader)
        {
            if (error)
                *error = RVMakeError(RVErrorBadResponse, @"Invalid Nostr relay WebSocket response.");
            return NO;
        }
        end = [header rangeOfData:[NSData dataWithBytes:"\r\n\r\n" length:4]
                          options:0
                            range:NSMakeRange(0, header.length)];
    }
    NSString *head = [[NSString alloc] initWithData:[header subdataWithRange:NSMakeRange(0, end.location)]
                                           encoding:NSISOLatin1StringEncoding]
                         ?: @"";
    NSString *statusLine = [[head componentsSeparatedByString:@"\r\n"] firstObject];
    NSArray *parts = [statusLine componentsSeparatedByString:@" "];
    NSInteger status = parts.count > 1 ? [parts[1] integerValue] : 0;
    if (status != 101)
    {
        if (error)
            *error =
                RVMakeError(status > 0 ? status : RVErrorBadResponse,
                             [NSString stringWithFormat:@"Unexpected Nostr relay response: %@", statusLine ?: @""]);
        return NO;
    }
    NSData *challenge = [[key stringByAppendingString:@"258EAFA5-E914-47DA-95CA-C5AB0DC85B11"]
        dataUsingEncoding:NSASCIIStringEncoding];
    uint8_t digest[CC_SHA1_DIGEST_LENGTH];
    CC_SHA1(challenge.bytes, (CC_LONG)challenge.length, digest);
    NSString *accept = [RVBase64 encode:[NSData dataWithBytes:digest length:sizeof(digest)]];
    BOOL valid = NO;
    for (NSString *line in [head componentsSeparatedByString:@"\r\n"])
    {
        NSRange colon = [line rangeOfString:@":"];
        if (colon.location == NSNotFound)
            continue;
        NSString *name = [[line substringToIndex:colon.location] lowercaseString];
        NSString *value = [[line substringFromIndex:colon.location + 1]
            stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
        if ([name isEqual:@"sec-websocket-accept"] && [value isEqual:accept])
            valid = YES;
    }
    if (!valid)
    {
        if (error)
            *error = RVMakeError(RVErrorBadResponse, @"Invalid Nostr relay WebSocket handshake.");
        return NO;
    }
    NSUInteger bodyStart = NSMaxRange(end);
    if (header.length > bodyStart)
        [_incoming appendData:[header subdataWithRange:NSMakeRange(bodyStart, header.length - bodyStart)]];
    return YES;
}

#pragma mark - Sending

- (BOOL)sendFrame:(uint8_t)opcode payload:(NSData *)payload error:(NSError **)error
{
    NSUInteger length = payload.length;
    NSMutableData *frame = [NSMutableData dataWithCapacity:length + 14];
    uint8_t head[14];
    NSUInteger h = 0;
    head[h++] = 0x80 | opcode; // a single, final frame
    if (length < 126)
    {
        head[h++] = 0x80 | (uint8_t)length; // (a client always masks)
    }
    else if (length <= 0xFFFF)
    {
        head[h++] = 0x80 | 126;
        head[h++] = (uint8_t)(length >> 8);
        head[h++] = (uint8_t)length;
    }
    else
    {
        head[h++] = 0x80 | 127;
        for (int i = 7; i >= 0; i--)
            head[h++] = (uint8_t)((unsigned long long)length >> (8 * i));
    }
    uint8_t mask[4];
    for (int i = 0; i < 4; i++)
        mask[i] = (uint8_t)arc4random_uniform(256);
    memcpy(head + h, mask, 4);
    h += 4;
    [frame appendBytes:head length:h];
    [frame appendData:payload];
    uint8_t *bytes = (uint8_t *)frame.mutableBytes + h;
    for (NSUInteger i = 0; i < length; i++)
        bytes[i] ^= mask[i % 4];
    [_writeLock lock];
    BOOL ok = [self.socket writeData:frame error:error];
    [_writeLock unlock];
    return ok;
}

- (BOOL)sendData:(NSData *)data error:(NSError **)error
{
    return [self sendFrame:RVOpBinary payload:data error:error];
}

- (BOOL)sendText:(NSString *)text error:(NSError **)error
{
    return [self sendFrame:RVOpText
                   payload:[text dataUsingEncoding:NSUTF8StringEncoding] ?: [NSData data]
                     error:error];
}

#pragma mark - Receiving

// The header of the frame at the start of the buffer: YES and its sizes when the whole frame has arrived
- (BOOL)frameAtStart:(NSUInteger *)headerLength
             payload:(unsigned long long *)payloadLength
              masked:(BOOL *)masked
{
    const uint8_t *b = _incoming.bytes;
    NSUInteger n = _incoming.length;
    if (n < 2)
        return NO;
    BOOL isMasked = (b[1] & 0x80) != 0;
    unsigned long long length = b[1] & 0x7F;
    NSUInteger pos = 2;
    if (length == 126)
    {
        if (n < 4)
            return NO;
        length = ((unsigned long long)b[2] << 8) | b[3];
        pos = 4;
    }
    else if (length == 127)
    {
        if (n < 10)
            return NO;
        length = 0;
        for (int i = 0; i < 8; i++)
            length = (length << 8) | b[2 + i];
        pos = 10;
    }
    if (isMasked)
        pos += 4;
    if (headerLength)
        *headerLength = pos;
    if (payloadLength)
        *payloadLength = length;
    if (masked)
        *masked = isMasked;
    if (length > RVWebSocketMaxFrame)
        return YES; // (reported as an error by the caller)
    return n >= pos + length;
}

- (NSArray *)takeFrames:(BOOL *)closed error:(NSError **)error
{
    NSMutableArray *texts = [NSMutableArray array];
    NSUInteger headerLength = 0;
    unsigned long long payloadLength = 0;
    BOOL masked = NO;
    while ([self frameAtStart:&headerLength payload:&payloadLength masked:&masked])
    {
        if (payloadLength > RVWebSocketMaxFrame)
        {
            if (error)
                *error = RVMakeError(RVErrorBadResponse, @"Invalid Nostr relay WebSocket response.");
            if (closed)
                *closed = YES;
            return texts;
        }
        const uint8_t *b = _incoming.bytes;
        BOOL fin = (b[0] & 0x80) != 0;
        uint8_t opcode = b[0] & 0x0F;
        NSMutableData *payload = [NSMutableData dataWithBytes:b + headerLength
                                                       length:(NSUInteger)payloadLength];
        if (masked)
        {
            const uint8_t *mask = b + headerLength - 4;
            uint8_t *p = payload.mutableBytes;
            for (NSUInteger i = 0; i < payload.length; i++)
                p[i] ^= mask[i % 4];
        }
        [_incoming replaceBytesInRange:NSMakeRange(0, headerLength + (NSUInteger)payloadLength)
                             withBytes:NULL
                                length:0];

        switch (opcode)
        {
        case RVOpText:
        case RVOpBinary:
            _message = payload;
            _messageIsText = (opcode == RVOpText);
            break;
        case RVOpContinuation:
            if (_message)
                [_message appendData:payload];
            break;
        case RVOpPing:
            [self sendFrame:RVOpPong payload:payload error:NULL];
            continue;
        case RVOpPong:
            continue;
        case RVOpClose:
            [self sendFrame:RVOpClose payload:[NSData data] error:NULL];
            if (closed)
                *closed = YES;
            return texts;
        default:
            continue;
        }
        if (_message.length > RVWebSocketMaxFrame)
        {
            if (error)
                *error = RVMakeError(RVErrorBadResponse, @"Nostr relay message exceeds the size limit.");
            if (closed)
                *closed = YES;
            return texts;
        }
        if (fin && _message)
        {
            [texts addObject:_message];
            _message = nil;
        }
    }
    return texts;
}

- (NSArray *)readMessages:(BOOL *)closed error:(NSError **)error
{
    if (closed)
        *closed = NO;
    NSArray *ready = [self takeFrames:closed error:error];
    if (ready.count || (closed && *closed))
        return ready;
    uint8_t chunk[16384];
    NSError *readError = nil;
    NSInteger n = [self.socket readIntoBuffer:chunk maxLength:sizeof(chunk) error:&readError];
    if (n == 0)
    {
        if (closed)
            *closed = YES;
        return @[];
    }
    if (n < 0)
    {
        if (readError.code == RVErrorTimeout)
            return @[]; // (nothing complete in time: the caller reads again)
        if (error)
            *error = readError;
        if (closed)
            *closed = YES;
        return @[];
    }
    [_incoming appendBytes:chunk length:(NSUInteger)n];
    return [self takeFrames:closed error:error];
}

#pragma mark - Ending

- (void)cancel
{
    [self.socket cancel];
}

- (void)close
{
    [self.socket close];
    self.socket = nil;
}

@end
