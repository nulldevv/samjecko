#import <Foundation/Foundation.h>

typedef NS_ENUM(NSInteger, OGOAuthProtocolMode) {
    OGOAuthProtocolModeNone = 0,
    OGOAuthProtocolModeGoogle = 1,
    OGOAuthProtocolModeFacebook = 2,
};

typedef void (^OGOAuthTokenCallback)(NSString *token, NSString *errorMessage);

@interface OGOAuthURLProtocol : NSURLProtocol

+ (void)beginSessionWithMode:(OGOAuthProtocolMode)mode callback:(OGOAuthTokenCallback)callback;
+ (void)endSession;
+ (BOOL)isSessionActive;

// Helper to extract an access_token from any URL/fragment/query/JSON string
+ (NSString *)extractAccessTokenFromString:(NSString *)text;

@end
