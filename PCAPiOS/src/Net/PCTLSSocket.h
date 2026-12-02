#import <Foundation/Foundation.h>

@interface PCTLSSocket : NSObject

+ (void)warmUp;
+ (BOOL)caBundleAvailable;
+ (NSInteger)caCertificateCount;

@property (nonatomic) BOOL plain;

- (BOOL)connectToHost:(NSString *)host port:(int)port verify:(BOOL)verify
     connectTimeoutMs:(int)connectMs readTimeoutMs:(int)readMs error:(NSError **)error;
- (BOOL)writeData:(NSData *)data error:(NSError **)error;
- (NSInteger)readIntoBuffer:(void *)buffer maxLength:(NSUInteger)maxLength error:(NSError **)error;
- (void)cancel;
- (void)close;

@property (nonatomic, readonly) NSString *cipherSuite;
@property (nonatomic, readonly) NSString *tlsVersion;

@end
