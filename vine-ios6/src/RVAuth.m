#import "RVAuth.h"
#import "RVCommon.h"
#import "RVHTTPRequest.h"
#import "RVIDMap.h"
#import <Security/Security.h>
#import <CommonCrypto/CommonDigest.h>

static NSString * const RVLoginOrigin = @"https://login.divine.video";
static NSString * const RVClientID = @"Revine";
// Used as an OAuth identity, not a callback server: headless login returns the
// authorization code directly. No credential or code is sent to this URL.
static NSString * const RVRedirect = @"https://login.divine.video/callback";
static NSString * const RVSessionService = @"com.ios6.revine.divine";

static BOOL RVPublicKeyValid(NSString *key)
{
    return key.length == 64 && [key rangeOfCharacterFromSet:
        [[NSCharacterSet characterSetWithCharactersInString:@"0123456789abcdef"] invertedSet]].location == NSNotFound;
}

static NSString *RVBase64URL(NSData *data)
{
    // NSData's base64 API is newer than iOS 6.
    static const char alphabet[] = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_";
    const unsigned char *bytes = data.bytes;
    NSMutableString *result = [NSMutableString string];
    for (NSUInteger i = 0; i < data.length; i += 3) {
        unsigned int value = (unsigned int)bytes[i] << 16;
        if (i + 1 < data.length) value |= (unsigned int)bytes[i + 1] << 8;
        if (i + 2 < data.length) value |= bytes[i + 2];
        [result appendFormat:@"%c%c", alphabet[(value >> 18) & 63], alphabet[(value >> 12) & 63]];
        if (i + 1 < data.length) [result appendFormat:@"%c", alphabet[(value >> 6) & 63]];
        if (i + 2 < data.length) [result appendFormat:@"%c", alphabet[value & 63]];
    }
    return result;
}

static NSString *RVRandom(void)
{
    unsigned char bytes[32];
    if (SecRandomCopyBytes(kSecRandomDefault, sizeof(bytes), bytes) != errSecSuccess) return nil;
    return RVBase64URL([NSData dataWithBytes:bytes length:sizeof(bytes)]);
}

static NSDictionary *RVAuthRequest(NSString *path, NSDictionary *body, NSString *token, NSError **error)
{
    RVHTTPRequest *request = [[RVHTTPRequest alloc] initWithMethod:@"POST"
        URL:[NSURL URLWithString:[RVLoginOrigin stringByAppendingString:path]]];
    NSMutableDictionary *headers = [@{@"Content-Type": @"application/json", @"Accept": @"application/json",
        @"User-Agent": @"Revine/0.2.0 (Vine compatibility client)"} mutableCopy];
    if (token.length) headers[@"Authorization"] = [@"Bearer " stringByAppendingString:token];
    request.headers = headers;
    request.body = [NSJSONSerialization dataWithJSONObject:body options:0 error:error];
    if (!request.body) return nil;
    request.verifyTLS = YES;
    request.retryOnStaleConnection = NO;
    request.connectTimeout = 15;
    request.readTimeout = 30;
    __block NSError *failure = nil;
    request.onComplete = ^(NSError *err) { failure = err; };
    [request runSynchronously];
    request.onComplete = nil;
    if (failure) {
        if (error) *error = RVMakeError(RVErrorNetwork, L(@"LoginNetworkError"));
        return nil;
    }
    NSDictionary *answer = request.responseBody.length ? RVDict([NSJSONSerialization JSONObjectWithData:request.responseBody options:0 error:NULL]) : nil;
    if (request.statusCode < 200 || request.statusCode >= 300 || !answer || answer[@"error"]) {
        NSInteger status = request.statusCode;
        NSString *message = status == 429 ? L(@"LoginRateLimited") :
            status == 401 ? L(@"LoginInvalid") :
            status == 400 || status == 403 ? L(@"LoginVerify") : L(@"LoginNetworkError");
        if(status==403 && [path isEqual:@"/api/nostr"])message=L(@"SocialLogin");
        // Never log/reflect a response body, token, email or password into Vine.
        if (error) *error = RVMakeError(status >= 400 ? status : RVErrorBadResponse, message);
        return nil;
    }
    return answer;
}

@implementation RVAuth

+ (NSMutableDictionary *)keychainQuery
{
    return [@{(__bridge id)kSecClass: (__bridge id)kSecClassGenericPassword,
        (__bridge id)kSecAttrService: RVSessionService,
        (__bridge id)kSecAttrAccount: @"current"} mutableCopy];
}

+ (NSDictionary *)session
{
    NSMutableDictionary *query = [self keychainQuery];
    query[(__bridge id)kSecReturnData] = @YES;
    CFTypeRef result = NULL;
    if (SecItemCopyMatching((__bridge CFDictionaryRef)query, &result) != errSecSuccess || !result) return nil;
    NSData *data = CFBridgingRelease(result);
    NSDictionary *session = RVDict([NSJSONSerialization JSONObjectWithData:data options:0 error:NULL]);
    if (!RVPublicKeyValid(RVStr(session[@"pubkey"])) || !RVStr(session[@"access_token"]).length ||
        !RVStr(session[@"local_key"]).length) return nil;
    return session;
}

+ (BOOL)save:(NSDictionary *)session error:(NSError **)error
{
    NSData *data = [NSJSONSerialization dataWithJSONObject:session options:0 error:NULL];
    NSMutableDictionary *query = [self keychainQuery];
    NSDictionary *attributes = @{(__bridge id)kSecValueData: data,
        (__bridge id)kSecAttrAccessible: (__bridge id)kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly};
    OSStatus status = SecItemUpdate((__bridge CFDictionaryRef)query, (__bridge CFDictionaryRef)attributes);
    if (status == errSecItemNotFound) {
        [query addEntriesFromDictionary:attributes];
        status = SecItemAdd((__bridge CFDictionaryRef)query, NULL);
    }
    if (status == errSecSuccess) return YES;
    if (error) *error = RVMakeError(RVErrorBadResponse, L(@"LoginStorageError"));
    return NO;
}

+ (NSString *)publicKey
{
    @synchronized (self) { return [self session][@"pubkey"]; }
}

+ (NSString *)localSessionKey
{
    @synchronized (self) { return [self session][@"local_key"]; }
}

+ (NSString *)publicKeyForSessionKey:(NSString *)key error:(NSError **)error
{
    @synchronized (self) {
        if (!key.length || ![key isEqualToString:[self session][@"local_key"]]) return nil;
        return [self ensureSession:error] ? [self session][@"pubkey"] : nil;
    }
}

+ (NSDictionary *)loginEmail:(NSString *)email password:(NSString *)password error:(NSError **)error
{
    @synchronized (self) {
        if (!email.length || !password.length || [email rangeOfString:@"@"].location == NSNotFound) {
            if (error) *error = RVMakeError(400, L(@"LoginNeedsEmail"));
            return nil;
        }
        NSString *verifier = RVRandom();
        NSString *state = RVRandom();
        if (!verifier || !state) {
            if (error) *error = RVMakeError(RVErrorBadResponse, L(@"LoginStorageError"));
            return nil;
        }
        NSData *bytes = [verifier dataUsingEncoding:NSASCIIStringEncoding];
        unsigned char digest[CC_SHA256_DIGEST_LENGTH];
        CC_SHA256(bytes.bytes, (CC_LONG)bytes.length, digest);
        NSString *challenge = RVBase64URL([NSData dataWithBytes:digest length:sizeof(digest)]);
        NSDictionary *login = RVAuthRequest(@"/api/headless/login", @{
            @"email": email, @"password": password, @"client_id": RVClientID, @"redirect_uri": RVRedirect,
            @"scope": @"policy:full", @"code_challenge": challenge,
            @"code_challenge_method": @"S256", @"state": state}, nil, error);
        if (!login) return nil;
        NSString *pubkey = [RVStr(login[@"pubkey"]) lowercaseString];
        NSString *code = RVStr(login[@"code"]);
        if (![login[@"success"] boolValue] || !code.length || !RVPublicKeyValid(pubkey) ||
            ![RVStr(login[@"state"]) isEqualToString:state]) {
            if (error) *error = RVMakeError(RVErrorBadResponse, L(@"LoginInvalidResponse"));
            return nil;
        }
        NSDictionary *tokens = RVAuthRequest(@"/api/oauth/token", @{
            @"grant_type": @"authorization_code", @"code": code, @"client_id": RVClientID,
            @"redirect_uri": RVRedirect, @"code_verifier": verifier}, nil, error);
        NSString *access = RVStr(tokens[@"access_token"]);
        if (!tokens) return nil;
        if (!access.length || [tokens[@"expires_in"] doubleValue] <= 0) {
            if (error) *error = RVMakeError(RVErrorBadResponse, L(@"LoginInvalidResponse"));
            return nil;
        }
        NSDictionary *identity = RVAuthRequest(@"/api/nostr", @{@"method": @"get_public_key", @"params": @[]}, access, error);
        if (!identity) return nil;
        if (![RVStr(identity[@"result"]) isEqualToString:pubkey]) {
            if (error) *error = RVMakeError(RVErrorBadResponse, L(@"LoginInvalidResponse"));
            return nil;
        }
        NSString *localSecret = RVRandom();
        if (!localSecret) {
            if (error) *error = RVMakeError(RVErrorBadResponse, L(@"LoginStorageError"));
            return nil;
        }
        NSString *localKey = [NSString stringWithFormat:@"%lld-%@", [RVIDMap idForHex:pubkey kind:RVIDKindUser], localSecret];
        NSDictionary *session = @{@"pubkey": pubkey, @"local_key": localKey,
            @"access_token": access, @"refresh_token": RVStr(tokens[@"refresh_token"]) ?: @"",
            @"expires_at": @([[NSDate date] timeIntervalSince1970] + MAX(0, [tokens[@"expires_in"] doubleValue]))};
        if (![self save:session error:error]) return nil;
        [RVIDMap flush];
        return session;
    }
}

+ (BOOL)ensureSession:(NSError **)error
{
    @synchronized (self) {
        NSDictionary *session = [self session];
        if (!session) {
            if (error) *error = RVMakeError(401, L(@"LoginExpired"));
            return NO;
        }
        if ([session[@"expires_at"] doubleValue] > [[NSDate date] timeIntervalSince1970] + 60) return YES;
        NSString *refresh = RVStr(session[@"refresh_token"]);
        if (!refresh.length) {
            if (error) *error = RVMakeError(401, L(@"LoginExpired"));
            return NO;
        }
        NSDictionary *tokens = RVAuthRequest(@"/api/oauth/token", @{@"grant_type": @"refresh_token",
            @"refresh_token": refresh, @"client_id": RVClientID}, nil, error);
        if (!tokens) return NO; // No retries: refresh credentials may be rotated.
        NSString *access = RVStr(tokens[@"access_token"]);
        NSString *nextRefresh = RVStr(tokens[@"refresh_token"]);
        if (!access.length || !nextRefresh.length || [tokens[@"expires_in"] doubleValue] <= 0) {
            if (error) *error = RVMakeError(RVErrorBadResponse, L(@"LoginInvalidResponse"));
            return NO;
        }
        // The authenticated token endpoint binds this refresh grant to the
        // original identity. Persist rotation before any additional request.
        NSMutableDictionary *renewed = [session mutableCopy];
        renewed[@"access_token"] = access;
        renewed[@"refresh_token"] = nextRefresh;
        renewed[@"expires_at"] = @([[NSDate date] timeIntervalSince1970] + MAX(0, [tokens[@"expires_in"] doubleValue]));
        return [self save:renewed error:error];
    }
}

+ (BOOL)logout:(NSError **)error
{
    @synchronized (self) {
        OSStatus status = SecItemDelete((__bridge CFDictionaryRef)[self keychainQuery]);
        if (status == errSecSuccess || status == errSecItemNotFound) return YES;
        if (error) *error = RVMakeError(RVErrorBadResponse, L(@"LoginStorageError"));
        return NO;
    }
}

+ (NSDictionary *)signEventKind:(NSInteger)kind content:(NSString *)content tags:(NSArray *)tags error:(NSError **)error
{
    @synchronized (self) {
        // Only the event kinds needed by Vine's explicit user actions. Signing
        // does not publish anything; the relay must acknowledge a separate send.
        NSSet *allowed = [NSSet setWithObjects:@0, @3, @5, @6, @7, @16, @1111, @24242, @34236, nil];
        if (![allowed containsObject:@(kind)] || ![content isKindOfClass:[NSString class]] ||
            ![tags isKindOfClass:[NSArray class]] || content.length > 65536 || tags.count > 256) {
            if (error) *error = RVMakeError(400, @"Invalid event");
            return nil;
        }
        for (id tag in tags) {
            if (![tag isKindOfClass:[NSArray class]] || [tag count] > 32) {
                if (error) *error = RVMakeError(400, @"Invalid event tag");
                return nil;
            }
            for (id value in tag) if (![value isKindOfClass:[NSString class]]) {
                if (error) *error = RVMakeError(400, @"Invalid event tag");
                return nil;
            }
        }
        if (![self ensureSession:error]) return nil;
        NSDictionary *session = [self session];
        NSDictionary *event = @{@"kind":@(kind), @"content":content, @"tags":tags,
            @"pubkey":session[@"pubkey"], @"created_at":@((long long)[[NSDate date] timeIntervalSince1970])};
        NSDictionary *reply = RVAuthRequest(@"/api/nostr", @{@"method":@"sign_event", @"params":@[event]}, session[@"access_token"], error);
        id result = reply[@"result"];
        if ([result isKindOfClass:[NSString class]]) {
            NSData *data = [result dataUsingEncoding:NSUTF8StringEncoding];
            result = data ? [NSJSONSerialization JSONObjectWithData:data options:0 error:NULL] : nil;
        }
        NSDictionary *signedEvent = RVDict(result);
        if (!reply) return nil;
        BOOL matches = [signedEvent[@"pubkey"] isEqual:event[@"pubkey"]] &&
            [signedEvent[@"kind"] isEqual:event[@"kind"]] && [signedEvent[@"content"] isEqual:content] &&
            [signedEvent[@"tags"] isEqual:tags] && [signedEvent[@"created_at"] isEqual:event[@"created_at"]] &&
            RVPublicKeyValid(RVStr(signedEvent[@"id"])) && RVStr(signedEvent[@"sig"]).length == 128;
        if (!matches) {
            if (error) *error = RVMakeError(RVErrorBadResponse, L(@"LoginInvalidResponse"));
            return nil;
        }
        return signedEvent;
    }
}

+ (void)showLoginHelp
{
    dispatch_async(dispatch_get_main_queue(), ^{
        NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
        if ([defaults boolForKey:@"RVLoginHelp030"]) return;
        [defaults setBool:YES forKey:@"RVLoginHelp030"];
        [[[UIAlertView alloc] initWithTitle:L(@"LoginTitle") message:L(@"LoginHelp") delegate:nil
            cancelButtonTitle:L(@"OK") otherButtonTitles:nil] show];
    });
}
@end
