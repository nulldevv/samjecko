#import <Foundation/Foundation.h>

typedef NS_ENUM(NSInteger, S6DeviceAuthState) {
    S6DeviceAuthIdle, S6DeviceAuthRequesting, S6DeviceAuthWaiting,
    S6DeviceAuthConnecting, S6DeviceAuthComplete, S6DeviceAuthFailed
};

// RFC 8628 pairing. Tokens and the private device code are never logged or put in URLs.
@interface S6DeviceAuth : NSObject
@property (atomic, readonly) S6DeviceAuthState state;
@property (atomic, readonly, copy) NSString *userCode;
@property (atomic, readonly, strong) NSURL *verificationURL;
@property (atomic, readonly, strong) NSDate *expiresAt;
@property (atomic, readonly, strong) NSError *error;
@property (nonatomic, copy) void (^onChange)(void);
+ (NSDictionary *)protocolSelfTest; // no network requests or account changes
- (void)start;
- (void)cancel;
@end
