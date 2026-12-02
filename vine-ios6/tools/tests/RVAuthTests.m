// Runs on a jailbroken iOS 6 device. Network calls are fixtures, and Keychain
// operations use an isolated service. No real account or credentials are used.
#import <Foundation/Foundation.h>
#import <Security/Security.h>
#import <objc/runtime.h>
#import <CommonCrypto/CommonDigest.h>
#import "RVAuth.h"
#import "RVCommon.h"
#import "RVIDMap.h"
#import "RVHTTPRequest.h"

static NSMutableArray *fixtures;
static NSString *service;
static NSString * const pubkey = @"0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef";
static NSDictionary *keychainQuery(id self, SEL cmd)
{
    return [@{(__bridge id)kSecClass:(__bridge id)kSecClassGenericPassword,
        (__bridge id)kSecAttrService:service, (__bridge id)kSecAttrAccount:@"current"} mutableCopy];
}
static void require(BOOL value, NSString *message)
{
    if (!value) @throw [NSException exceptionWithName:@"TestFailed" reason:message userInfo:nil];
}
static void fixture(NSString *path, NSDictionary *result, NSInteger status)
{
    [fixtures addObject:@{@"path":path, @"result":result, @"status":@(status)}];
}
static NSDictionary *tokens(NSString *access, NSString *refresh, double expiry)
{
    return @{@"access_token":access, @"refresh_token":refresh, @"expires_in":@(expiry)};
}
static void loginFixtures(double expiry, NSString *identity)
{
    fixture(@"/api/headless/login", @{@"success":@YES, @"code":@"fixture-code", @"pubkey":pubkey}, 200);
    fixture(@"/api/oauth/token", tokens(@"fixture-access", @"fixture-refresh", expiry), 200);
    fixture(@"/api/nostr", @{@"result":identity}, 200);
}

@interface RVHTTPRequest ()
@property (nonatomic, readwrite, copy) NSString *method;
@property (nonatomic, readwrite, strong) NSURL *url;
@property (nonatomic, readwrite) NSInteger statusCode;
@property (nonatomic, readwrite, strong) NSData *responseBody;
@end
@implementation RVHTTPRequest
- (instancetype)initWithMethod:(NSString *)method URL:(NSURL *)url
{
    if ((self = [super init])) { self.method = method; self.url = url; }
    return self;
}
- (void)runSynchronously
{
    require(fixtures.count > 0, @"Unexpected request / write retry");
    NSDictionary *next = fixtures[0]; [fixtures removeObjectAtIndex:0];
    require(self.verifyTLS, @"TLS verification disabled");
    require(!self.retryOnStaleConnection, @"Authentication transport may replay a one-use grant");
    require([self.url.host isEqualToString:@"login.divine.video"], @"Credentials sent to another host");
    require([self.url.path isEqualToString:next[@"path"]], @"Wrong login endpoint");
    NSDictionary *body = [NSJSONSerialization JSONObjectWithData:self.body options:0 error:NULL];
    NSMutableDictionary *result = [next[@"result"] mutableCopy];
    if ([self.url.path isEqualToString:@"/api/headless/login"]) {
        require([body[@"client_id"] isEqualToString:@"Revine"], @"Misidentified client");
        require([body[@"scope"] isEqualToString:@"policy:full"], @"Excessive scope");
        require([body[@"code_challenge_method"] isEqualToString:@"S256"], @"Missing PKCE");
        require([body[@"code_challenge"] length] == 43, @"Bad challenge length");
        require([body[@"password"] isEqualToString:@"fixture-password"], @"Missing password");
        if (!result[@"state"]) result[@"state"] = body[@"state"];
        // Keep challenge just for checking the next fixture's exchange.
        if (fixtures.count && [fixtures[0][@"path"] isEqualToString:@"/api/oauth/token"]) {
            NSMutableDictionary *exchange = [fixtures[0] mutableCopy];
            exchange[@"challenge"] = body[@"code_challenge"];
            fixtures[0] = exchange;
        }
    } else {
        require(!body[@"password"] && !body[@"email"], @"Password forwarded beyond login");
    }
    if (next[@"challenge"]) {
        NSData *value = [body[@"code_verifier"] dataUsingEncoding:NSASCIIStringEncoding];
        unsigned char digest[CC_SHA256_DIGEST_LENGTH]; CC_SHA256(value.bytes, (CC_LONG)value.length, digest);
        // Independently encode the verifier hash with a bit accumulator and
        // compare it with the challenge sent before the exchange.
        static const char alphabet[] = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_";
        NSMutableString *encoded = [NSMutableString string];
        unsigned int accumulator = 0; int bits = 0;
        for (NSUInteger i = 0; i < sizeof(digest); i++) {
            accumulator = (accumulator << 8) | digest[i]; bits += 8;
            while (bits >= 6) { bits -= 6; [encoded appendFormat:@"%c", alphabet[(accumulator >> bits) & 63]]; }
        }
        if (bits) [encoded appendFormat:@"%c", alphabet[(accumulator << (6-bits)) & 63]];
        require([encoded isEqualToString:next[@"challenge"]], @"PKCE challenge / verifier mismatch");
    }
    self.statusCode = [next[@"status"] integerValue];
    self.responseBody = [NSJSONSerialization dataWithJSONObject:result options:0 error:NULL];
    if (self.onComplete) self.onComplete(nil);
}
@end

// ID mapping is not under test; keep the auth harness away from Vine's files.
@implementation RVIDMap
+ (long long)idForHex:(NSString *)hex kind:(RVIDKind)kind { return 123456789; }
+ (void)flush {}
@end

int main(void)
{
    @autoreleasepool {
        service = [@"com.ios6.revine.auth-tests." stringByAppendingString:[[NSUUID UUID] UUIDString]];
        method_setImplementation(class_getClassMethod([RVAuth class], @selector(keychainQuery)), (IMP)keychainQuery);
        fixtures = [NSMutableArray array];
        int status = 0;
        @try {
            NSError *error = nil;
            require(![RVAuth loginEmail:@"" password:@"" error:&error] && error.code == 400, @"Empty credentials accepted");
            require(fixtures.count == 0, @"Invalid input made a network request");
            fixture(@"/api/headless/login", @{}, 401);
            error = nil;
            require(![RVAuth loginEmail:@"fixture@example.invalid" password:@"fixture-password" error:&error] && error.code == 401,
                @"Rejected credentials became a successful guest login");
            require(![RVAuth publicKey], @"Failed login persisted identity");
            loginFixtures(3600, pubkey);
            NSDictionary *session = [RVAuth loginEmail:@"fixture@example.invalid" password:@"fixture-password" error:&error];
            require(session != nil && [session[@"pubkey"] isEqualToString:pubkey], @"Successful login failed");
            NSString *localKey = [RVAuth localSessionKey];
            require(![localKey isEqualToString:@"fixture-access"] && ![localKey isEqualToString:@"fixture-refresh"], @"Vine received real token");
            require([[RVAuth publicKeyForSessionKey:localKey error:&error] isEqualToString:pubkey], @"Session did not restore from Keychain");
            require(![RVAuth publicKeyForSessionKey:@"wrong-local-key" error:NULL], @"Unrelated local key acquired account");
            fixture(@"/api/headless/login", @{}, 429);
            error = nil;
            require(![RVAuth loginEmail:@"fixture@example.invalid" password:@"fixture-password" error:&error] && error.code == 429, @"Rate limit ignored");
            require([[RVAuth localSessionKey] isEqualToString:localKey], @"Failed replacement damaged existing account");
            loginFixtures(3600, @"ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff");
            require(![RVAuth loginEmail:@"fixture@example.invalid" password:@"fixture-password" error:&error], @"Mismatched identity accepted");
            require([[RVAuth localSessionKey] isEqualToString:localKey], @"Identity mismatch replaced account");
            fixture(@"/api/headless/login", @{@"success":@YES, @"code":@"fixture-code", @"pubkey":pubkey, @"state":@"wrong"}, 200);
            require(![RVAuth loginEmail:@"fixture@example.invalid" password:@"fixture-password" error:&error], @"Wrong OAuth state accepted");
            require(fixtures.count == 0, @"Unexpected request after bad state");
            loginFixtures(1, pubkey);
            require([RVAuth loginEmail:@"fixture@example.invalid" password:@"fixture-password" error:&error] != nil, @"Expiring session setup failed");
            localKey = [RVAuth localSessionKey];
            fixture(@"/api/oauth/token", tokens(@"fixture-access-2", @"fixture-refresh-2", 3600), 200);
            require([RVAuth ensureSession:&error], @"Refresh failed");
            require([[RVAuth localSessionKey] isEqualToString:localKey], @"Refresh invalidated Vine local id");
            require([RVAuth ensureSession:&error] && fixtures.count == 0, @"Valid session unnecessarily refreshed");
            loginFixtures(1, pubkey);
            require([RVAuth loginEmail:@"fixture@example.invalid" password:@"fixture-password" error:&error] != nil, @"Failure session setup failed");
            fixture(@"/api/oauth/token", @{}, 401);
            require(![RVAuth ensureSession:&error] && fixtures.count == 0, @"Rejected refresh retried or succeeded");
            require([RVAuth logout:&error] && ![RVAuth publicKey] && ![RVAuth localSessionKey], @"Logout retained credentials");
            require([RVAuth logout:&error], @"Repeated logout failed");
            require(fixtures.count == 0, @"Unconsumed network fixtures");
            puts("PASS: input, rejection, PKCE, state, identity, local token isolation, Keychain restoration, account replacement, refresh rotation, refresh failure, logout");
        } @catch (NSException *e) {
            fprintf(stderr, "FAIL: %s\n", [e.reason UTF8String]); status = 1;
        }
        SecItemDelete((__bridge CFDictionaryRef)keychainQuery(nil, NULL));
        return status;
    }
}
