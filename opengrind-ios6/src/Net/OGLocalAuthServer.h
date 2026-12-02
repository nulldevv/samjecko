#import <Foundation/Foundation.h>

typedef void (^OGLocalAuthReceiveBlock)(NSString *kind, NSString *token);

// Lightweight LAN HTTP server for receiving OAuth tokens or session authTokens from another device/browser.
@interface OGLocalAuthServer : NSObject

@property (nonatomic, readonly) BOOL isRunning;
@property (nonatomic, readonly) uint16_t port;
@property (nonatomic, readonly, copy) NSString *localAddress;
@property (nonatomic, readonly, copy) NSString *serverURLString;

- (BOOL)startOnPreferredPort:(uint16_t)preferredPort onToken:(OGLocalAuthReceiveBlock)onToken;
- (void)stop;

+ (NSString *)wifiIPAddress;

@end
