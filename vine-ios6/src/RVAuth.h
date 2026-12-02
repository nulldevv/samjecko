#import <Foundation/Foundation.h>

// Official diVine Keycast login. Passwords only live for the login request; the
// original Vine app receives an opaque local session id, never a Keycast token.
@interface RVAuth : NSObject
+ (NSDictionary *)loginEmail:(NSString *)email password:(NSString *)password error:(NSError **)error;
+ (NSString *)publicKey;
+ (NSString *)localSessionKey;
+ (NSString *)publicKeyForSessionKey:(NSString *)key error:(NSError **)error;
+ (BOOL)ensureSession:(NSError **)error;
+ (BOOL)logout:(NSError **)error;
+ (NSDictionary *)signEventKind:(NSInteger)kind content:(NSString *)content tags:(NSArray *)tags error:(NSError **)error;
+ (void)showLoginHelp;
@end
