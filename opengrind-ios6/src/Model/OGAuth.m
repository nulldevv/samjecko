#import "OGAuth.h"
#import "OGCommon.h"
#import "TNKeychain.h"
#import "TNSettings.h"
#import "TNUtils.h"
#import "TNHTTP.h"
#import "OGGeohash.h"
#import "OGDeviceKey.h"

static NSString * const kKC_SessionId        = @"og.sessionId";
static NSString * const kKC_AuthToken        = @"og.authToken";
static NSString * const kKC_ProfileId        = @"og.profileId";
static NSString * const kKC_ThirdPartyUserId = @"og.thirdPartyUserId";
static NSString * const kKC_Email            = @"og.email";
static NSString * const kKC_XmppToken        = @"og.xmppToken";
static NSString * const kKC_SessionKind      = @"og.sessionKind";
static NSString * const kKC_Roles            = @"og.roles";
static NSString * const kKC_DeviceIdentity   = @"og.deviceIdentity";
static NSString * const kKC_DeviceKeyPrefix  = @"og.deviceKey.";

// Region bypass geohashes used during session creation/refresh (not browse geohash)
static NSString * const kOGHondurasGeohash = @"d48s8k8yuv00";
static NSString * const kOGNigeriaGeohash  = @"s1f0k8yuv000";

@interface OGAuth ()
@property (nonatomic, copy) NSString *sessionId;
@property (nonatomic, copy) NSString *authToken;
@property (nonatomic, copy) NSString *profileId;
@property (nonatomic, copy) NSString *thirdPartyUserId;
@property (nonatomic, copy) NSString *email;
@property (nonatomic, copy) NSString *xmppToken;
@property (nonatomic) OGSessionKind sessionKind;
@property (nonatomic, copy) NSString *role;
@property (nonatomic, copy) NSString *rolesHeader;
@property (nonatomic, strong) OGDeviceIdentity *deviceIdentity;
@property (nonatomic, strong) OGDeviceKey *deviceKey;
@property (nonatomic, copy) NSString *lastAuthError;
@property (nonatomic, strong) NSMutableArray *refreshWaiters;
@property (nonatomic) BOOL isRefreshing;
@end

@implementation OGAuth

+ (instancetype)shared
{
    static OGAuth *instance;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[OGAuth alloc] init];
    });
    return instance;
}

- (instancetype)init
{
    if ((self = [super init])) {
        _refreshWaiters = [NSMutableArray array];
        [self loadFromKeychain];
    }
    return self;
}

- (void)loadFromKeychain
{
    _sessionId = [TNKeychain stringForKey:kKC_SessionId] ?: @"";
    _authToken = [TNKeychain stringForKey:kKC_AuthToken] ?: @"";
    _profileId = [TNKeychain stringForKey:kKC_ProfileId] ?: @"";
    _thirdPartyUserId = [TNKeychain stringForKey:kKC_ThirdPartyUserId] ?: @"";
    _email = [TNKeychain stringForKey:kKC_Email] ?: @"";
    _xmppToken = [TNKeychain stringForKey:kKC_XmppToken] ?: @"";
    _sessionKind = (OGSessionKind)[[TNKeychain stringForKey:kKC_SessionKind] integerValue];

    NSString *storedRole = [TNKeychain stringForKey:kKC_Roles];
    _role = storedRole.length ? storedRole : @"FREE";
    _rolesHeader = [NSString stringWithFormat:@"[%@]", _role];

    NSString *devJson = [TNKeychain stringForKey:kKC_DeviceIdentity];
    if (devJson.length > 2) {
        id parsed = [TNUtils JSONObjectFromData:[devJson dataUsingEncoding:NSUTF8StringEncoding]];
        _deviceIdentity = [OGDeviceIdentity fromDictionary:OGDict(parsed)];
    }
    if (!_deviceIdentity) {
        _deviceIdentity = [OGDeviceIdentity generateRandom];
        [self persistDeviceIdentity];
    }

    if (_sessionId.length > 0) {
        [self applyClaimsFromJWT:_sessionId];
    }
    [self loadDeviceKeyIfNeeded];
}

- (void)persistDeviceIdentity
{
    NSData *data = [TNUtils JSONDataFromObject:[self.deviceIdentity toDictionary]];
    if (data) {
        NSString *json = [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
        [TNKeychain setString:json forKey:kKC_DeviceIdentity];
    }
}

- (void)persistSession
{
    [TNKeychain setString:self.sessionId ?: @"" forKey:kKC_SessionId];
    [TNKeychain setString:self.authToken ?: @"" forKey:kKC_AuthToken];
    [TNKeychain setString:self.profileId ?: @"" forKey:kKC_ProfileId];
    [TNKeychain setString:self.thirdPartyUserId ?: @"" forKey:kKC_ThirdPartyUserId];
    [TNKeychain setString:self.email ?: @"" forKey:kKC_Email];
    [TNKeychain setString:self.xmppToken ?: @"" forKey:kKC_XmppToken];
    [TNKeychain setString:[NSString stringWithFormat:@"%ld", (long)self.sessionKind] forKey:kKC_SessionKind];
    [TNKeychain setString:self.role ?: @"FREE" forKey:kKC_Roles];
}

- (void)loadDeviceKeyIfNeeded
{
    NSString *uid = self.profileId.length ? self.profileId : @"default";
    NSString *k = [kKC_DeviceKeyPrefix stringByAppendingString:uid];
    NSString *storedPriv = [TNKeychain stringForKey:k];
    if (storedPriv.length > 0) {
        self.deviceKey = [OGDeviceKey keyFromStoredPrivateKey:storedPriv userId:uid];
    }
    if (!self.deviceKey) {
        self.deviceKey = nil;
    }
}

- (OGDeviceKey *)ensureDeviceKey
{
    NSString *uid = self.profileId.length ? self.profileId : @"default";
    if (!self.deviceKey || ![self.deviceKey.userId isEqualToString:uid]) {
        NSString *k = [kKC_DeviceKeyPrefix stringByAppendingString:uid];
        NSString *storedPriv = [TNKeychain stringForKey:k];
        if (storedPriv.length > 0) {
            self.deviceKey = [OGDeviceKey keyFromStoredPrivateKey:storedPriv userId:uid];
        }
        if (!self.deviceKey) {
            self.deviceKey = [OGDeviceKey generateForUserId:uid];
            if (self.deviceKey.privateKeyBase64Url.length > 0) {
                [TNKeychain setString:self.deviceKey.privateKeyBase64Url forKey:k];
            }
        }
    }
    return self.deviceKey;
}

- (void)rotateDeviceIdentity
{
    self.deviceIdentity = [OGDeviceIdentity generateRandom];
    [self persistDeviceIdentity];
}

- (BOOL)isDemoMode
{
    return [TNSettings demoMode];
}

- (BOOL)isLoggedIn
{
    return [TNSettings demoMode] || self.sessionId.length > 0;
}

- (NSString *)currentBrowseGeohash
{
    return [OGGeohash encodeLatitude:[TNSettings lastLatitude] longitude:[TNSettings lastLongitude]];
}

- (NSString *)effectiveSessionGeohash
{
    if ([TNSettings enableBypassGeohash]) {
        NSString *region = [[TNSettings bypassRegion] lowercaseString];
        if ([region isEqualToString:@"nigeria"]) return kOGNigeriaGeohash;
        return kOGHondurasGeohash;
    }
    return [self currentBrowseGeohash];
}

- (NSString *)formattedTierForUA
{
    NSString *r = self.role.length ? [self.role uppercaseString] : @"FREE";
    if ([r isEqualToString:@"XTRA"]) return @"Xtra";
    if ([r isEqualToString:@"UNLIMITED"]) return @"Unlimited";
    return @"Free";
}

- (NSString *)currentUserAgent
{
    return [self.deviceIdentity userAgentWithTier:[self formattedTierForUA]];
}

- (NSArray *)orderedGrindrHeadersWithAuth:(BOOL)withAuth includeAccept:(BOOL)includeAccept
{
    return [self orderedGrindrHeadersWithAuth:withAuth
                                includeAccept:includeAccept
                        requireRealDeviceInfo:NO
                        requireAnonDeviceInfo:NO];
}

- (NSArray *)orderedGrindrHeadersWithAuth:(BOOL)withAuth
                            includeAccept:(BOOL)includeAccept
                    requireRealDeviceInfo:(BOOL)realInfo
                    requireAnonDeviceInfo:(BOOL)anonInfo
{
    NSMutableArray *pairs = [NSMutableArray array];
    NSString *tz = [[NSTimeZone localTimeZone] name];
    if (!tz.length) tz = self.deviceIdentity.timezone.length ? self.deviceIdentity.timezone : @"UTC";

    if (withAuth && self.sessionId.length > 0) {
        [pairs addObject:@[@"authorization", [NSString stringWithFormat:@"Grindr3 %@", self.sessionId]]];
    }
    [pairs addObject:@[@"l-time-zone", tz]];
    if (withAuth && self.rolesHeader.length > 0) {
        [pairs addObject:@[@"l-grindr-roles", self.rolesHeader]];
    }

    NSString *deviceInfo = nil;
    if (anonInfo) {
        OGDeviceIdentity *anon = [OGDeviceIdentity generateRandom];
        deviceInfo = [anon lDeviceInfoHeader];
    } else if (realInfo || !withAuth) {
        deviceInfo = [self.deviceIdentity lDeviceInfoHeader];
    } else {
        deviceInfo = [self.deviceIdentity lDeviceInfoHeader];
    }
    if (deviceInfo.length > 0) {
        [pairs addObject:@[@"l-device-info", deviceInfo]];
    }

    if (includeAccept) {
        [pairs addObject:@[@"accept", @"application/json"]];
    }

    [pairs addObject:@[@"user-agent", [self currentUserAgent]]];
    [pairs addObject:@[@"l-locale", @"en_US"]];
    [pairs addObject:@[@"accept-language", @"en-US"]];
    return pairs;
}

- (NSDictionary *)decodeJWTPayload:(NSString *)jwt
{
    if (!jwt.length) return nil;
    NSArray *parts = [jwt componentsSeparatedByString:@"."];
    if (parts.count < 2) return nil;
    NSData *payloadData = [OGDeviceKey base64UrlDecode:[parts objectAtIndex:1]];
    if (!payloadData) return nil;
    id obj = [TNUtils JSONObjectFromData:payloadData];
    return OGDict(obj);
}

- (void)applyClaimsFromJWT:(NSString *)jwt
{
    NSDictionary *claims = [self decodeJWTPayload:jwt];
    if (!claims) return;
    NSString *pid = OGStr([claims objectForKey:@"profileId"]);
    if (!pid.length) pid = OGStr([claims objectForKey:@"sub"]);
    if (pid.length && !self.profileId.length) {
        self.profileId = pid;
    }
    NSArray *roles = OGArr([claims objectForKey:@"roles"]);
    if (roles.count > 0) {
        NSMutableArray *upper = [NSMutableArray array];
        for (id r in roles) {
            NSString *rs = OGStr(r);
            if (rs.length) [upper addObject:[rs uppercaseString]];
        }
        if (upper.count > 0) {
            self.role = [upper objectAtIndex:0];
            self.rolesHeader = [NSString stringWithFormat:@"[%@]", [upper componentsJoinedByString:@","]];
        }
    }
}

- (void)applySessionResponse:(NSDictionary *)resp kind:(OGSessionKind)kind email:(NSString *)email
{
    [TNSettings setDemoMode:NO];
    [TNSettings save];

    NSString *sid = OGStr([resp objectForKey:@"sessionId"]);
    NSString *at = OGStr([resp objectForKey:@"authToken"]);
    NSString *pid = OGStr([resp objectForKey:@"profileId"]);
    NSString *tpuid = OGStr([resp objectForKey:@"thirdPartyUserId"]);
    NSString *xmpp = OGStr([resp objectForKey:@"xmppToken"]);

    if (sid.length) self.sessionId = sid;
    if (at.length) self.authToken = at;
    if (pid.length) self.profileId = pid;
    if (tpuid.length) self.thirdPartyUserId = tpuid;
    if (xmpp.length) self.xmppToken = xmpp;
    if (email.length) self.email = email;
    self.sessionKind = kind;
    self.lastAuthError = nil;

    if (!self.role.length) self.role = @"FREE";
    if (!self.rolesHeader.length) self.rolesHeader = @"[FREE]";
    [self applyClaimsFromJWT:self.sessionId];
    [self persistSession];
    [self loadDeviceKeyIfNeeded];

    [[NSNotificationCenter defaultCenter] postNotificationName:OGAuthDidChangeNotification object:self];
}

- (NSString *)friendlyAuthErrorFromStatus:(NSInteger)status json:(id)json error:(NSError *)error
{
    NSDictionary *d = OGDict(json);
    NSString *code = OGStr([d objectForKey:@"code"]);
    NSString *detail = OGStr([d objectForKey:@"detail"]);
    NSString *msg = OGStr([d objectForKey:@"message"]);
    if (detail.length) return detail;
    if (msg.length) return msg;
    if (code.length) return [NSString stringWithFormat:@"Error %ld (%@)", (long)status, code];
    if (status == 403) return @"Blocked by edge security (403). Check device fingerprint or network.";
    if (error.localizedDescription.length) return error.localizedDescription;
    return [NSString stringWithFormat:@"Authentication failed (%ld)", (long)status];
}

- (void)postSessionEndpoint:(NSString *)path
                    payload:(NSDictionary *)payload
                       kind:(OGSessionKind)kind
                      email:(NSString *)email
                 completion:(void (^)(NSError *error))completion
{
    NSString *url = [[TNSettings apiBaseURL] stringByAppendingString:path];
    NSData *body = [TNUtils JSONDataFromObject:payload];
    NSMutableArray *headers = [[self orderedGrindrHeadersWithAuth:NO
                                                     includeAccept:YES
                                             requireRealDeviceInfo:YES
                                             requireAnonDeviceInfo:NO] mutableCopy];
    [headers addObject:@[@"content-type", @"application/json; charset=UTF-8"]];

    [TNHTTP request:@"POST"
                url:url
 orderedHeaderPairs:headers
               body:body
           gzipOnly:YES
    followRedirects:NO
            retries:0
         completion:^(NSInteger status, NSData *respBody, NSDictionary *respHeaders, NSError *error) {
             id json = respBody.length ? [TNUtils JSONObjectFromData:respBody] : nil;
             NSDictionary *dict = OGDict(json);
             if (!error && status >= 200 && status < 300 && dict && OGStr([dict objectForKey:@"sessionId"]).length > 0) {
                 [self applySessionResponse:dict kind:kind email:email];
                 if (completion) completion(nil);
                 return;
             }
             NSString *errMsg = [self friendlyAuthErrorFromStatus:status json:json error:error];
             self.lastAuthError = errMsg;
             if (completion) completion(OGMakeError(status ?: -1, errMsg));
         }];
}

- (void)loginWithGoogleToken:(NSString *)token completion:(void (^)(NSError *error))completion
{
    NSString *clean = [token stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (!clean.length) {
        if (completion) completion(OGMakeError(400, @"Google access token is empty."));
        return;
    }
    NSDictionary *payload = @{
        @"thirdPartyVendor": @2,
        @"thirdPartyToken": clean,
        @"geohash": [self effectiveSessionGeohash]
    };
    [self postSessionEndpoint:@"/v8/sessions/thirdparty"
                      payload:payload
                         kind:OGSessionKindGoogle
                        email:nil
                   completion:completion];
}

- (void)loginWithFacebookToken:(NSString *)token completion:(void (^)(NSError *error))completion
{
    NSString *clean = [token stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (!clean.length) {
        if (completion) completion(OGMakeError(400, @"Facebook access token is empty."));
        return;
    }
    NSDictionary *payload = @{
        @"thirdPartyVendor": @1,
        @"thirdPartyToken": clean,
        @"geohash": [self effectiveSessionGeohash]
    };
    [self postSessionEndpoint:@"/v8/sessions/thirdparty"
                      payload:payload
                         kind:OGSessionKindFacebook
                        email:nil
                   completion:completion];
}

- (void)loginWithEmail:(NSString *)email
              password:(NSString *)password
          captchaToken:(NSString *)captchaToken
            completion:(void (^)(NSError *error))completion
{
    NSString *cleanEmail = [email stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (!cleanEmail.length || !password.length) {
        if (completion) completion(OGMakeError(400, @"Email and password are required."));
        return;
    }
    NSMutableDictionary *payload = [NSMutableDictionary dictionaryWithObjectsAndKeys:
                                    cleanEmail, @"email",
                                    password, @"password",
                                    [NSNull null], @"token",
                                    [self effectiveSessionGeohash], @"geohash",
                                    nil];
    NSString *path = @"/v8/sessions";
    if (captchaToken.length > 0) {
        path = @"/v9/sessions";
        [payload setObject:captchaToken forKey:@"captchaToken"];
    }
    [self postSessionEndpoint:path payload:payload kind:OGSessionKindEmail email:cleanEmail completion:completion];
}

- (void)importSessionWithSessionId:(NSString *)sessionId
                         authToken:(NSString *)authToken
                         profileId:(NSString *)profileId
                  thirdPartyUserId:(NSString *)thirdPartyUserId
                       sessionKind:(OGSessionKind)kind
                        completion:(void (^)(NSError *error))completion
{
    NSString *sid = [sessionId stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] ?: @"";
    if ([sid hasPrefix:@"Grindr3 "]) sid = [[sid substringFromIndex:8] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
    NSString *at = [authToken stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] ?: @"";
    NSString *pid = [profileId stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] ?: @"";
    NSString *tp = [thirdPartyUserId stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] ?: @"";

    if (!sid.length && !at.length) {
        if (completion) completion(OGMakeError(400, @"Provide a Session JWT or Auth Token."));
        return;
    }

    [TNSettings setDemoMode:NO];
    [TNSettings save];

    self.sessionId = sid;
    self.authToken = at;
    self.profileId = pid;
    self.thirdPartyUserId = tp;
    self.sessionKind = kind;
    self.role = @"FREE";
    self.rolesHeader = @"[FREE]";
    if (sid.length > 0) {
        [self applyClaimsFromJWT:sid];
        [self persistSession];
        [self loadDeviceKeyIfNeeded];
        [[NSNotificationCenter defaultCenter] postNotificationName:OGAuthDidChangeNotification object:self];
        if (completion) completion(nil);
        return;
    }

    [self persistSession];
    [self refreshSessionWithCompletion:^(BOOL refreshed, NSError *error) {
        if (completion) completion(refreshed ? nil : (error ?: OGMakeError(401, @"Failed to mint session from authToken")));
    }];
}

- (void)finishRefreshWithSuccess:(BOOL)ok error:(NSError *)error
{
    NSArray *waiters = [self.refreshWaiters copy];
    [self.refreshWaiters removeAllObjects];
    self.isRefreshing = NO;
    for (void (^block)(BOOL, NSError *) in waiters) {
        block(ok, error);
    }
}

- (void)refreshSessionWithCompletion:(void (^)(BOOL refreshed, NSError *error))completion
{
    if ([TNSettings demoMode]) {
        if (completion) completion(YES, nil);
        return;
    }
    if (!self.authToken.length) {
        if (completion) completion(NO, OGMakeError(401, @"No refresh authToken stored."));
        return;
    }

    if (completion) {
        [self.refreshWaiters addObject:[completion copy]];
    }
    if (self.isRefreshing) return;
    self.isRefreshing = YES;

    if (self.sessionKind == OGSessionKindEmail && self.email.length > 0) {
        NSDictionary *payload = @{
            @"email": self.email,
            @"authToken": self.authToken,
            @"token": [NSNull null],
            @"geohash": [self effectiveSessionGeohash]
        };
        [self postSessionEndpoint:@"/v8/sessions" payload:payload kind:OGSessionKindEmail email:self.email completion:^(NSError *error) {
            [self finishRefreshWithSuccess:(error == nil) error:error];
        }];
        return;
    }

    if (self.thirdPartyUserId.length > 0) {
        NSDictionary *payload = @{
            @"thirdPartyUserId": self.thirdPartyUserId,
            @"authToken": self.authToken,
            @"geohash": [self effectiveSessionGeohash]
        };
        [self postSessionEndpoint:@"/v8/sessions/thirdparty" payload:payload kind:self.sessionKind ?: OGSessionKindGoogle email:nil completion:^(NSError *error) {
            [self finishRefreshWithSuccess:(error == nil) error:error];
        }];
        return;
    }

    [self finishRefreshWithSuccess:NO error:OGMakeError(401, @"Missing account identifier for refresh.")];
}

- (void)enableDemoMode
{
    [TNSettings setDemoMode:YES];
    [TNSettings save];
    self.profileId = @"9990001";
    self.role = @"XTRA";
    self.rolesHeader = @"[XTRA]";
    self.lastAuthError = nil;
    [[NSNotificationCenter defaultCenter] postNotificationName:OGAuthDidChangeNotification object:self];
}

- (void)logout
{
    [TNSettings setDemoMode:NO];
    [TNSettings save];
    self.sessionId = @"";
    self.authToken = @"";
    self.profileId = @"";
    self.thirdPartyUserId = @"";
    self.email = @"";
    self.xmppToken = @"";
    self.role = @"FREE";
    self.rolesHeader = @"[FREE]";
    self.lastAuthError = nil;
    [self persistSession];
    [[NSNotificationCenter defaultCenter] postNotificationName:OGAuthDidChangeNotification object:self];
}

@end
