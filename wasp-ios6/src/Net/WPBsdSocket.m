// WPBsdSocket.m - Asynchronous line-buffered TCP socket for iOS 6.
#import "WPBsdSocket.h"
#import "WPCommon.h"

@interface WPBsdSocket () {
    NSInputStream *_inputStream;
    NSOutputStream *_outputStream;
    NSMutableData *_readBuffer;
    NSMutableData *_writeBuffer;
    BOOL _inputOpen;
    BOOL _outputOpen;
    NSTimer *_timeoutTimer;
}

@property (nonatomic, readwrite) BOOL isConnected;
@property (nonatomic, readwrite) BOOL isConnecting;
@property (nonatomic, readwrite) NSString *connectedHost;
@property (nonatomic, readwrite) NSInteger connectedPort;

@end

@implementation WPBsdSocket

- (instancetype)init
{
    self = [super init];
    if (self) {
        _readBuffer = [NSMutableData data];
        _writeBuffer = [NSMutableData data];
    }
    return self;
}

- (void)dealloc
{
    [self disconnect];
}

- (void)connectToHost:(NSString *)host port:(NSInteger)port timeout:(NSTimeInterval)timeout
{
    [self disconnect];

    if (!host || [host length] == 0 || port <= 0 || port > 65535) {
        NSError *err = WPMakeError(WPErrorNetwork, @"Invalid host or port");
        if ([self.delegate respondsToSelector:@selector(socket:didDisconnectWithError:)]) {
            [self.delegate socket:self didDisconnectWithError:err];
        }
        return;
    }

    self.connectedHost = host;
    self.connectedPort = port;
    self.isConnecting = YES;
    self.isConnected = NO;
    _inputOpen = NO;
    _outputOpen = NO;

    CFReadStreamRef readStream = NULL;
    CFWriteStreamRef writeStream = NULL;
    CFStreamCreatePairWithSocketToHost(kCFAllocatorDefault,
                                       (__bridge CFStringRef)host,
                                       (UInt32)port,
                                       &readStream,
                                       &writeStream);

    _inputStream = (__bridge_transfer NSInputStream *)readStream;
    _outputStream = (__bridge_transfer NSOutputStream *)writeStream;

    _inputStream.delegate = self;
    _outputStream.delegate = self;

    NSRunLoop *loop = [NSRunLoop mainRunLoop];
    [_inputStream scheduleInRunLoop:loop forMode:NSRunLoopCommonModes];
    [_outputStream scheduleInRunLoop:loop forMode:NSRunLoopCommonModes];

    [_inputStream open];
    [_outputStream open];

    if (timeout > 0) {
        _timeoutTimer = [NSTimer scheduledTimerWithTimeInterval:timeout
                                                         target:self
                                                       selector:@selector(handleConnectTimeout:)
                                                       userInfo:nil
                                                        repeats:NO];
    }
}

- (void)handleConnectTimeout:(NSTimer *)timer
{
    if (self.isConnecting && !self.isConnected) {
        WPLog(@"Connection to %@:%ld timed out", self.connectedHost, (long)self.connectedPort);
        NSError *err = WPMakeError(WPErrorTimeout, @"Connection timed out");
        [self cleanupStreams];
        if ([self.delegate respondsToSelector:@selector(socket:didDisconnectWithError:)]) {
            [self.delegate socket:self didDisconnectWithError:err];
        }
    }
}

- (void)disconnect
{
    [_timeoutTimer invalidate];
    _timeoutTimer = nil;

    BOOL wasConnected = self.isConnected || self.isConnecting;
    [self cleanupStreams];

    if (wasConnected && [self.delegate respondsToSelector:@selector(socket:didDisconnectWithError:)]) {
        [self.delegate socket:self didDisconnectWithError:nil];
    }
}

- (void)cleanupStreams
{
    [_timeoutTimer invalidate];
    _timeoutTimer = nil;
    self.isConnected = NO;
    self.isConnecting = NO;
    _inputOpen = NO;
    _outputOpen = NO;

    if (_inputStream) {
        [_inputStream close];
        [_inputStream removeFromRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
        _inputStream.delegate = nil;
        _inputStream = nil;
    }

    if (_outputStream) {
        [_outputStream close];
        [_outputStream removeFromRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
        _outputStream.delegate = nil;
        _outputStream = nil;
    }

    [_readBuffer setLength:0];
    [_writeBuffer setLength:0];
}

- (void)sendLine:(NSString *)line
{
    if (!line) return;
    if (![line hasSuffix:@"\r\n"]) {
        line = [line stringByAppendingString:@"\r\n"];
    }
    NSData *data = [line dataUsingEncoding:NSUTF8StringEncoding];
    [self sendData:data];
}

- (void)sendData:(NSData *)data
{
    if (!data || [data length] == 0) return;

    @synchronized(_writeBuffer) {
        [_writeBuffer appendData:data];
    }
    [self flushWriteBuffer];
}

- (void)flushWriteBuffer
{
    if (!self.isConnected || !_outputStream || ![_outputStream hasSpaceAvailable]) {
        return;
    }

    @synchronized(_writeBuffer) {
        if ([_writeBuffer length] == 0) return;

        NSInteger written = [_outputStream write:[_writeBuffer bytes] maxLength:[_writeBuffer length]];
        if (written > 0) {
            [_writeBuffer replaceBytesInRange:NSMakeRange(0, written) withBytes:NULL length:0];
        } else if (written < 0) {
            WPLog(@"Write error: %@", _outputStream.streamError);
            [self handleStreamError:_outputStream.streamError];
        }
    }
}

#pragma mark - NSStreamDelegate

- (void)stream:(NSStream *)aStream handleEvent:(NSStreamEvent)eventCode
{
    if (aStream != _inputStream && aStream != _outputStream) return;
    switch (eventCode) {
        case NSStreamEventOpenCompleted:
            if (aStream == _inputStream) _inputOpen = YES;
            if (aStream == _outputStream) _outputOpen = YES;

            if (_inputOpen && _outputOpen && self.isConnecting) {
                [_timeoutTimer invalidate];
                _timeoutTimer = nil;
                self.isConnecting = NO;
                self.isConnected = YES;
                WPLog(@"Connected to %@:%ld", self.connectedHost, (long)self.connectedPort);
                if ([self.delegate respondsToSelector:@selector(socketDidConnect:)]) {
                    [self.delegate socketDidConnect:self];
                }
                [self flushWriteBuffer];
            }
            break;

        case NSStreamEventHasBytesAvailable:
            if (aStream == _inputStream) {
                [self readAvailableBytes];
            }
            break;

        case NSStreamEventHasSpaceAvailable:
            if (aStream == _outputStream) {
                [self flushWriteBuffer];
            }
            break;

        case NSStreamEventErrorOccurred:
            [self handleStreamError:aStream.streamError];
            break;

        case NSStreamEventEndEncountered:
            WPLog(@"Socket remote closed connection");
            [self cleanupStreams];
            if ([self.delegate respondsToSelector:@selector(socket:didDisconnectWithError:)]) {
                [self.delegate socket:self didDisconnectWithError:nil];
            }
            break;

        default:
            break;
    }
}

- (void)readAvailableBytes
{
    uint8_t buf[4096];
    while ([_inputStream hasBytesAvailable]) {
        NSInteger len = [_inputStream read:buf maxLength:sizeof(buf)];
        if (len > 0) {
            [_readBuffer appendBytes:buf length:len];
        } else if (len < 0) {
            [self handleStreamError:_inputStream.streamError];
            return;
        } else {
            break;
        }
    }

    // Consume each line before calling the delegate: it may disconnect or reconnect.
    NSInputStream *source = _inputStream;
    while (_inputStream == source && source) {
        const uint8_t *bytes = _readBuffer.bytes;
        NSUInteger totalLen = _readBuffer.length;
        NSUInteger end = 0;
        while (end < totalLen && bytes[end] != '\n') end++;
        if (end == totalLen) break;
        NSUInteger lineLen = end;
        if (lineLen && bytes[lineLen - 1] == '\r') lineLen--;
        NSData *lineData = [NSData dataWithBytes:bytes length:lineLen];
        [_readBuffer replaceBytesInRange:NSMakeRange(0, end + 1) withBytes:NULL length:0];
        NSString *line = [[NSString alloc] initWithData:lineData encoding:NSUTF8StringEncoding];
        if (line.length && [self.delegate respondsToSelector:@selector(socket:didReceiveLine:)]) {
            [self.delegate socket:self didReceiveLine:line];
        }
    }
}

- (void)handleStreamError:(NSError *)error
{
    WPLog(@"Stream error: %@", error);
    [_timeoutTimer invalidate];
    _timeoutTimer = nil;
    [self cleanupStreams];
    if ([self.delegate respondsToSelector:@selector(socket:didDisconnectWithError:)]) {
        [self.delegate socket:self didDisconnectWithError:error];
    }
}

@end
