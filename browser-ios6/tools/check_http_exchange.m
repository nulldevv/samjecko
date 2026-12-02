// Link with the app's networking objects on an iOS test target.
// No real network or credentials: exercise the actual HTTP exchange/parser.
#import <Foundation/Foundation.h>
#import "BRHTTPRequest.h"
#import "BRTLSSocket.h"
#include <string.h>

@interface BRHTTPRequest (ExchangeTestEntry)
- (NSInteger)exchangeOnSocket:(BRTLSSocket *)socket reused:(BOOL)reused error:(NSError **)error;
@end

@interface BRFixtureRequest : BRHTTPRequest
@end
@implementation BRFixtureRequest
- (NSData *)serializedRequest {
    return [[NSString stringWithFormat:@"%@ /fixture HTTP/1.1\r\nHost: fixture.invalid\r\n\r\n", self.method] dataUsingEncoding:NSUTF8StringEncoding];
}
@end

@interface BRFixtureSocket : BRTLSSocket
@property (nonatomic, strong) NSData *wire;
@property (nonatomic) NSUInteger offset;
@property (nonatomic) NSUInteger writes;
@property (nonatomic) uint32_t configuredTimeout;
@property (nonatomic) uint32_t responseDelay;
@property (nonatomic) BOOL failWrite;
@property (nonatomic) BOOL failAfterWire;
@end
@implementation BRFixtureSocket
- (NSString *)tlsVersion { return @"fixture"; }
- (NSString *)cipherSuite { return @"fixture"; }
- (BOOL)isConnected { return YES; }
- (void)setReadTimeoutMs:(uint32_t)ms { self.configuredTimeout = ms; }
- (BOOL)writeData:(NSData *)data error:(NSError **)error {
    self.writes++;
    if (self.failWrite && error) *error = [NSError errorWithDomain:@"fixture" code:1 userInfo:nil];
    return !self.failWrite;
}
- (NSInteger)readIntoBuffer:(void *)buffer maxLength:(NSUInteger)maxLength error:(NSError **)error {
    if ((self.offset == 0 && self.responseDelay > self.configuredTimeout) ||
        (self.failAfterWire && self.offset >= self.wire.length)) {
        if (error) *error = [NSError errorWithDomain:@"fixture" code:2 userInfo:nil];
        return -1;
    }
    NSUInteger n = MIN(maxLength, self.wire.length - self.offset);
    if (n) memcpy(buffer, (const char *)self.wire.bytes + self.offset, n);
    self.offset += n;
    return (NSInteger)n;
}
- (void)close { }
- (void)cancel { }
@end

// Values of production BRExchangeResult, declared privately in BRHTTPRequest.m.
enum { FixtureDone = 0, FixtureRetry = 1, FixtureFailed = 2 };

static BRFixtureSocket *Fixture(NSString *wire) {
    BRFixtureSocket *s = [[BRFixtureSocket alloc] init];
    s.wire = [wire dataUsingEncoding:NSUTF8StringEncoding];
    s.configuredTimeout = 30000;
    return s;
}

static BRFixtureRequest *Check(NSString *method, BRFixtureSocket *socket, BOOL reused,
                  NSInteger expected, BOOL expectError) {
    BRFixtureRequest *r = [[BRFixtureRequest alloc] initWithMethod:method
                                    URL:[NSURL URLWithString:@"http://fixture.invalid/"]];
    r.readTimeout = 30;
    NSError *error = nil;
    NSInteger result = [r exchangeOnSocket:socket reused:reused error:&error];
    NSCAssert(result == expected, @"Exchange result %@: %ld != %ld", method, (long)result, (long)expected);
    NSCAssert((error != nil) == expectError, @"Error presence %@", method);
    NSCAssert(socket.writes == 1, @"Exchange must write once");
    if (reused) NSCAssert(socket.configuredTimeout == 30000, @"Preserve the requested timeout");
    return r;
}

int main(void) {
    @autoreleasepool {
        NSString *full = @"HTTP/1.1 200 OK\r\nContent-Length: 5\r\n\r\nhello";
        for (NSString *method in @[@"GET", @"POST"]) {
            BRFixtureSocket *slow = Fixture(full);
            slow.responseDelay = 12700; // deterministic simulated slow reply
            Check(method, slow, YES, FixtureDone, NO);
        }
        for (NSString *method in @[@"POST", @"PATCH", @"PUT", @"DELETE"]) {
            Check(method, Fixture(@""), YES, FixtureFailed, YES);
            BRFixtureSocket *failedSend = Fixture(@"");
            failedSend.failWrite = YES;
            Check(method, failedSend, YES, FixtureFailed, YES);
            BRFixtureSocket *timeout = Fixture(@"");
            timeout.responseDelay = 31000;
            Check(method, timeout, YES, FixtureFailed, YES);
        }
        Check(@"GET", Fixture(@""), YES, FixtureRetry, NO);
        Check(@"HEAD", Fixture(@""), YES, FixtureRetry, NO);
        Check(@"GET", Fixture(@""), NO, FixtureFailed, YES);
        BRFixtureSocket *partialHeader = Fixture(@"HTTP/1.1 200");
        partialHeader.failAfterWire = YES;
        Check(@"GET", partialHeader, YES, FixtureFailed, YES);
        NSCAssert(Check(@"GET", Fixture(@"HTTP/1.1 200 OK\r\nContent-Length: 100\r\n\r\n0123456789"), YES, FixtureDone, NO).bodyTruncated, @"Partial page remains marked uncacheable");
        NSCAssert(Check(@"GET", Fixture(@"HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\n\r\n5\r\nhello\r\n"), YES, FixtureDone, NO).bodyTruncated, @"Partial page remains marked uncacheable");
        NSCAssert(Check(@"GET", Fixture(@"HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\n\r\n5\r\nhe"), YES, FixtureDone, NO).bodyTruncated, @"Partial page remains marked uncacheable");
        Check(@"GET", Fixture(@"HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\n\r\n5\r\nhello\r\n0\r\n\r\n"), YES, FixtureDone, NO);
        Check(@"GET", Fixture(@"HTTP/1.0 200 OK\r\n\r\nhello"), YES, FixtureDone, NO);
        Check(@"GET", Fixture(@"HTTP/1.1 200 OK\r\nContent-Length: 0\r\n\r\n"), YES, FixtureDone, NO);
        NSLog(@"PASS: actual HTTP exchange mock-socket checks (no real network)");
    }
    return 0;
}
