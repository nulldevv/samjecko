#import "TNSettings.h"
#import "TNCommon.h"

#define DEF [NSUserDefaults standardUserDefaults]

@implementation TNSettings

+ (void)registerDefaults
{
    [DEF registerDefaults:@{
        @"verifyTLS": @YES,
        @"apiBaseURL": @"https://grindr.mobi",
        @"useImperialUnits": @NO,
        @"lastLatitude": @(50.0755),
        @"lastLongitude": @(14.4378),
        @"lastLocationName": @"Prague, CZ",
        @"enableBypassGeohash": @NO,
        @"bypassRegion": @"honduras",
        @"anonymousMode": @NO,
        @"demoMode": @NO,
    }];
}

+ (void)save { [DEF synchronize]; }

+ (void)notify
{
    TNMain(^{ [[NSNotificationCenter defaultCenter] postNotificationName:TNSettingsDidChangeNotification object:nil]; });
}

+ (BOOL)verifyTLS { return [DEF boolForKey:@"verifyTLS"]; }
+ (void)setVerifyTLS:(BOOL)value { [DEF setBool:value forKey:@"verifyTLS"]; [self notify]; }

+ (NSString *)apiBaseURL
{
    NSString *s = [DEF stringForKey:@"apiBaseURL"];
    if (!s.length) return @"https://grindr.mobi";
    while ([s hasSuffix:@"/"]) s = [s substringToIndex:s.length - 1];
    return s;
}

+ (void)setApiBaseURL:(NSString *)url
{
    NSString *trimmed = [url stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (trimmed.length) [DEF setObject:trimmed forKey:@"apiBaseURL"];
    else [DEF removeObjectForKey:@"apiBaseURL"];
    [self notify];
}

+ (BOOL)useImperialUnits { return [DEF boolForKey:@"useImperialUnits"]; }
+ (void)setUseImperialUnits:(BOOL)value { [DEF setBool:value forKey:@"useImperialUnits"]; [self notify]; }

+ (double)lastLatitude { return [DEF doubleForKey:@"lastLatitude"]; }
+ (void)setLastLatitude:(double)lat { [DEF setDouble:lat forKey:@"lastLatitude"]; }

+ (double)lastLongitude { return [DEF doubleForKey:@"lastLongitude"]; }
+ (void)setLastLongitude:(double)lon { [DEF setDouble:lon forKey:@"lastLongitude"]; }

+ (NSString *)lastLocationName { return [DEF stringForKey:@"lastLocationName"] ?: @"Prague, CZ"; }
+ (void)setLastLocationName:(NSString *)name { [DEF setObject:name ?: @"" forKey:@"lastLocationName"]; }

+ (BOOL)enableBypassGeohash { return [DEF boolForKey:@"enableBypassGeohash"]; }
+ (void)setEnableBypassGeohash:(BOOL)value { [DEF setBool:value forKey:@"enableBypassGeohash"]; [self notify]; }

+ (NSString *)bypassRegion { return [DEF stringForKey:@"bypassRegion"] ?: @"honduras"; }
+ (void)setBypassRegion:(NSString *)region { [DEF setObject:region ?: @"honduras" forKey:@"bypassRegion"]; [self notify]; }

+ (BOOL)anonymousMode { return [DEF boolForKey:@"anonymousMode"]; }
+ (void)setAnonymousMode:(BOOL)value { [DEF setBool:value forKey:@"anonymousMode"]; [self notify]; }

+ (BOOL)demoMode { return [DEF boolForKey:@"demoMode"]; }
+ (void)setDemoMode:(BOOL)value { [DEF setBool:value forKey:@"demoMode"]; [self notify]; }

@end
