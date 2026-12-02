#import <Foundation/Foundation.h>
#import "OGModels.h"

@class OGDeviceKey;

@interface OGAuth : NSObject

@property (nonatomic, readonly, copy) NSString *sessionId;
@property (nonatomic, readonly, copy) NSString *authToken;
@property (nonatomic, readonly, copy) NSString *profileId;
@property (nonatomic, readonly, copy) NSString *thirdPartyUserId;
@property (nonatomic, readonly, copy) NSString *email;
@property (nonatomic, readonly, copy) NSString *xmppToken;
@property (nonatomic, readonly) OGSessionKind sessionKind;
@property (nonatomic, readonly, copy) NSString *role;
@property (nonatomic, readonly, copy) NSString *rolesHeader;
@property (nonatomic, readonly, strong) OGDeviceIdentity *deviceIdentity;
@property (nonatomic, readonly, strong) OGDeviceKey *deviceKey;
@property (nonatomic, readonly) BOOL isLoggedIn;
@property (nonatomic, readonly) BOOL isDemoMode;
@property (nonatomic, readonly, copy) NSString *lastAuthError;

+ (instancetype)shared;

- (NSString *)currentBrowseGeohash;
- (NSString *)effectiveSessionGeohash;

- (NSArray *)orderedGrindrHeadersWithAuth:(BOOL)withAuth includeAccept:(BOOL)includeAccept;
- (NSArray *)orderedGrindrHeadersWithAuth:(BOOL)withAuth
                            includeAccept:(BOOL)includeAccept
                    requireRealDeviceInfo:(BOOL)realInfo
                    requireAnonDeviceInfo:(BOOL)anonInfo;
- (NSString *)currentUserAgent;

- (void)rotateDeviceIdentity;
- (OGDeviceKey *)ensureDeviceKey;

- (void)loginWithGoogleToken:(NSString *)token completion:(void (^)(NSError *error))completion;
- (void)loginWithFacebookToken:(NSString *)token completion:(void (^)(NSError *error))completion;
- (void)loginWithEmail:(NSString *)email
              password:(NSString *)password
          captchaToken:(NSString *)captchaToken
            completion:(void (^)(NSError *error))completion;
- (void)importSessionWithSessionId:(NSString *)sessionId
                         authToken:(NSString *)authToken
                         profileId:(NSString *)profileId
                  thirdPartyUserId:(NSString *)thirdPartyUserId
                       sessionKind:(OGSessionKind)kind
                        completion:(void (^)(NSError *error))completion;

- (void)refreshSessionWithCompletion:(void (^)(BOOL refreshed, NSError *error))completion;
- (void)enableDemoMode;
- (void)logout;

@end
