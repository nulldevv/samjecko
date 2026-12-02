#pragma clang diagnostic ignored "-Wunguarded-availability"
#import "TSAccount.h"
#import "TSCommon.h"
#import <Security/Security.h>

static NSString * const kTSAccountTypeKey = @"kTSAccountTypeKey";
static NSString * const kCSServerURLKey   = @"kCSServerURLKey";
static NSString * const kCSTailnetKey     = @"kCSTailnetKey";
static NSString * const kTSExitNodeIdKey  = @"kTSExitNodeIdKey";
static NSString * const kTSLastSyncKey    = @"kTSLastSyncKey";
static NSString * const kTSKeychainService = @"com.ios6.tailscale";
static NSString * const kTSKeychainAccount = @"tailscale_api_key";

@implementation TSAccount

+ (instancetype)sharedAccount
{
    static TSAccount *shared;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        shared = [[TSAccount alloc] init];
        [shared load];
    });
    return shared;
}

- (instancetype)init
{
    self = [super init];
    if (self) {
        _accountType = TSAccountTypeTailscale;
        _serverURL = @"https://api.tailscale.com";
        _tailnet = @"-";
    }
    return self;
}

- (BOOL)isConfigured
{
    if (self.accountType == TSAccountTypeDemo) return YES;
    if (self.accountType == TSAccountTypeLocalDaemon) {
        return self.serverURL.length > 0;
    }
    return (self.apiKey.length > 0);
}

- (NSString *)effectiveBaseURL
{
    if (self.accountType == TSAccountTypeTailscale) {
        return @"https://api.tailscale.com";
    }
    NSString *url = self.serverURL;
    if (!url.length) return @"https://api.tailscale.com";
    if ([url hasSuffix:@"/"]) {
        url = [url substringToIndex:url.length - 1];
    }
    return url;
}

- (void)load
{
    NSUserDefaults *defs = [NSUserDefaults standardUserDefaults];
    if ([defs objectForKey:kTSAccountTypeKey]) {
        _accountType = (TSAccountType)[defs integerForKey:kTSAccountTypeKey];
    }
    if ([defs stringForKey:kCSServerURLKey]) {
        _serverURL = [defs stringForKey:kCSServerURLKey];
    }
    if ([defs stringForKey:kCSTailnetKey]) {
        _tailnet = [defs stringForKey:kCSTailnetKey];
    }
    _selectedExitNodeId = [defs stringForKey:kTSExitNodeIdKey];
    _lastSyncDate = [defs objectForKey:kTSLastSyncKey];

    // Read API key from Keychain, with fallback to prefs
    _apiKey = [self readKeychainString];
    if (!_apiKey.length) {
        _apiKey = [defs stringForKey:@"kTSAPIKeyFallback"];
    }
}

- (void)save
{
    NSUserDefaults *defs = [NSUserDefaults standardUserDefaults];
    [defs setInteger:self.accountType forKey:kTSAccountTypeKey];
    [defs setObject:self.serverURL forKey:kCSServerURLKey];
    [defs setObject:self.tailnet forKey:kCSTailnetKey];
    [defs setObject:self.selectedExitNodeId forKey:kTSExitNodeIdKey];
    [defs setObject:self.lastSyncDate forKey:kTSLastSyncKey];

    if (self.apiKey.length) {
        [self writeKeychainString:self.apiKey];
        [defs setObject:self.apiKey forKey:@"kTSAPIKeyFallback"];
    } else {
        [self deleteKeychainString];
        [defs removeObjectForKey:@"kTSAPIKeyFallback"];
    }
    [defs synchronize];

    [[NSNotificationCenter defaultCenter] postNotificationName:TSAccountDidChangeNotification object:self];
}

- (void)clear
{
    self.apiKey = nil;
    self.selectedExitNodeId = nil;
    self.lastSyncDate = nil;
    self.accountType = TSAccountTypeTailscale;
    self.serverURL = @"https://api.tailscale.com";
    self.tailnet = @"-";
    [self save];
}

#pragma mark - Keychain Helpers

- (NSString *)readKeychainString
{
    NSDictionary *query = @{
        (__bridge id)kSecClass: (__bridge id)kSecClassGenericPassword,
        (__bridge id)kSecAttrService: kTSKeychainService,
        (__bridge id)kSecAttrAccount: kTSKeychainAccount,
        (__bridge id)kSecReturnData: (id)kCFBooleanTrue,
        (__bridge id)kSecMatchLimit: (__bridge id)kSecMatchLimitOne
    };
    CFTypeRef result = NULL;
    OSStatus status = SecItemCopyMatching((__bridge CFDictionaryRef)query, &result);
    if (status == errSecSuccess && result) {
        NSData *data = (__bridge_transfer NSData *)result;
        return [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
    }
    return nil;
}

- (void)writeKeychainString:(NSString *)str
{
    NSData *data = [str dataUsingEncoding:NSUTF8StringEncoding];
    [self deleteKeychainString];

    NSDictionary *query = @{
        (__bridge id)kSecClass: (__bridge id)kSecClassGenericPassword,
        (__bridge id)kSecAttrService: kTSKeychainService,
        (__bridge id)kSecAttrAccount: kTSKeychainAccount,
        (__bridge id)kSecValueData: data
    };
    SecItemAdd((__bridge CFDictionaryRef)query, NULL);
}

- (void)deleteKeychainString
{
    NSDictionary *query = @{
        (__bridge id)kSecClass: (__bridge id)kSecClassGenericPassword,
        (__bridge id)kSecAttrService: kTSKeychainService,
        (__bridge id)kSecAttrAccount: kTSKeychainAccount
    };
    SecItemDelete((__bridge CFDictionaryRef)query);
}

@end
