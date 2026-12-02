#import "PCSettings.h"
#import "PCCommon.h"
#include <sys/stat.h>

@implementation PCSettings

+ (instancetype)sharedSettings
{
    static PCSettings *shared = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        shared = [[PCSettings alloc] init];
    });
    return shared;
}

- (instancetype)init
{
    self = [super init];
    if (self) {
        NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
        _captureEnabled = [d objectForKey:@"captureEnabled"] ? [d boolForKey:@"captureEnabled"] : YES;
        _hookEnabled = [d objectForKey:@"hookEnabled"] ? [d boolForKey:@"hookEnabled"] : YES;
        _proxyEnabled = [d objectForKey:@"proxyEnabled"] ? [d boolForKey:@"proxyEnabled"] : YES;
        _backgroundKeepAlive = [d objectForKey:@"backgroundKeepAlive"] ? [d boolForKey:@"backgroundKeepAlive"] : YES;
        _captureBodies = [d objectForKey:@"captureBodies"] ? [d boolForKey:@"captureBodies"] : YES;
        _verifyTLS = [d objectForKey:@"verifyTLS"] ? [d boolForKey:@"verifyTLS"] : NO;
        _proxyPort = [d integerForKey:@"proxyPort"] > 0 ? [d integerForKey:@"proxyPort"] : 8888;
        _collectorPort = [d integerForKey:@"collectorPort"] > 0 ? [d integerForKey:@"collectorPort"] : 28765;
        _filterBundleId = [d stringForKey:@"filterBundleId"] ?: @"";
        NSDictionary *savedRules = [d dictionaryForKey:@"hostRewriteRules"];
        _hostRewriteRules = savedRules ? [savedRules copy] : @{};
        [self syncSpoolConfig];
    }
    return self;
}

- (void)syncSpoolConfig
{
    NSDictionary *cfg = @{
        @"captureEnabled": @(self.captureEnabled && self.hookEnabled),
        @"captureBodies": @(self.captureBodies),
        @"collectorPort": @(self.collectorPort),
        @"filterBundleId": self.filterBundleId ?: @"",
        @"hostRewriteRules": self.hostRewriteRules ?: @{}
    };
    NSString *path = PCSpoolConfigFilePath();
    [cfg writeToFile:path atomically:YES];
    chmod([path fileSystemRepresentation], 0666);
}

- (void)save
{
    NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
    [d setBool:self.captureEnabled forKey:@"captureEnabled"];
    [d setBool:self.hookEnabled forKey:@"hookEnabled"];
    [d setBool:self.proxyEnabled forKey:@"proxyEnabled"];
    [d setBool:self.backgroundKeepAlive forKey:@"backgroundKeepAlive"];
    [d setBool:self.captureBodies forKey:@"captureBodies"];
    [d setBool:self.verifyTLS forKey:@"verifyTLS"];
    [d setInteger:self.proxyPort forKey:@"proxyPort"];
    [d setInteger:self.collectorPort forKey:@"collectorPort"];
    [d setObject:self.filterBundleId ?: @"" forKey:@"filterBundleId"];
    [d setObject:self.hostRewriteRules ?: @{} forKey:@"hostRewriteRules"];
    [d synchronize];
    [self syncSpoolConfig];
    PCMain(^{
        [[NSNotificationCenter defaultCenter] postNotificationName:PCSettingsDidChangeNotification object:self];
    });
}

- (void)setRewriteTarget:(NSString *)targetHost forHost:(NSString *)sourceHost
{
    NSString *src = [[sourceHost ?: @"" stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] lowercaseString];
    NSString *dst = [targetHost ?: @"" stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (!src.length || !dst.length) return;
    NSMutableDictionary *m = [NSMutableDictionary dictionaryWithDictionary:self.hostRewriteRules ?: @{}];
    m[src] = dst;
    self.hostRewriteRules = [m copy];
    [self save];
}

- (void)removeRewriteForHost:(NSString *)sourceHost
{
    NSString *src = [[sourceHost ?: @"" stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] lowercaseString];
    if (!src.length) return;
    NSMutableDictionary *m = [NSMutableDictionary dictionaryWithDictionary:self.hostRewriteRules ?: @{}];
    [m removeObjectForKey:src];
    self.hostRewriteRules = [m copy];
    [self save];
}

- (NSString *)rewrittenHostForHost:(NSString *)sourceHost
{
    if (!sourceHost.length) return nil;
    NSString *key = [sourceHost lowercaseString];
    return self.hostRewriteRules[key];
}

@end
