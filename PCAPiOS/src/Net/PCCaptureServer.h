#import <Foundation/Foundation.h>

// Parses a TLS ClientHello packet to extract SNI hostname, TLS version string, and cipher suite summary.
BOOL PCParseTLSClientHello(const uint8_t *bytes, size_t len,
                           NSString **outSNI, NSString **outVersion, NSString **outCiphers);

@interface PCCaptureServer : NSObject

@property (nonatomic, readonly) BOOL isRunning;
@property (nonatomic, readonly) NSInteger activeProxyPort;
@property (nonatomic, readonly) NSInteger activeCollectorPort;

+ (instancetype)sharedServer;

- (void)startCapture;
- (void)stopCapture;
- (void)syncWithSettings;

@end
