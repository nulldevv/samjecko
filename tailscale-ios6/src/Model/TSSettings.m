#pragma clang diagnostic ignored "-Wunguarded-availability"
#import "TSSettings.h"
#import "TSCommon.h"

static NSString * const kTSSettingsDarkKey        = @"kTSSettingsDarkKey";
static NSString * const kTSSettingsRefreshKey     = @"kTSSettingsRefreshKey";
static NSString * const kTSSettingsShowOfflineKey = @"kTSSettingsShowOfflineKey";
static NSString * const kTSSettingsPingCountKey   = @"kTSSettingsPingCountKey";
static NSString * const kTSSettingsDNSDomainKey   = @"kTSSettingsDNSDomainKey";

@implementation TSSettings

+ (instancetype)sharedSettings
{
    static TSSettings *shared;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        shared = [[TSSettings alloc] init];
        [shared load];
    });
    return shared;
}

- (instancetype)init
{
    self = [super init];
    if (self) {
        _isDarkMode = NO;
        _autoRefreshInterval = 30;
        _showOfflineNodes = YES;
        _defaultPingCount = 5;
        _tailnetDNSDomain = @"tailnet.ts.net";
    }
    return self;
}

- (void)load
{
    NSUserDefaults *defs = [NSUserDefaults standardUserDefaults];
    if ([defs objectForKey:kTSSettingsDarkKey]) {
        _isDarkMode = [defs boolForKey:kTSSettingsDarkKey];
    }
    if ([defs objectForKey:kTSSettingsRefreshKey]) {
        _autoRefreshInterval = [defs integerForKey:kTSSettingsRefreshKey];
    }
    if ([defs objectForKey:kTSSettingsShowOfflineKey]) {
        _showOfflineNodes = [defs boolForKey:kTSSettingsShowOfflineKey];
    }
    if ([defs objectForKey:kTSSettingsPingCountKey]) {
        _defaultPingCount = [defs integerForKey:kTSSettingsPingCountKey];
    }
    if ([defs stringForKey:kTSSettingsDNSDomainKey]) {
        _tailnetDNSDomain = [defs stringForKey:kTSSettingsDNSDomainKey];
    }
}

- (void)save
{
    NSUserDefaults *defs = [NSUserDefaults standardUserDefaults];
    [defs setBool:self.isDarkMode forKey:kTSSettingsDarkKey];
    [defs setInteger:self.autoRefreshInterval forKey:kTSSettingsRefreshKey];
    [defs setBool:self.showOfflineNodes forKey:kTSSettingsShowOfflineKey];
    [defs setInteger:self.defaultPingCount forKey:kTSSettingsPingCountKey];
    [defs setObject:self.tailnetDNSDomain forKey:kTSSettingsDNSDomainKey];
    [defs synchronize];

    [[NSNotificationCenter defaultCenter] postNotificationName:TSSettingsDidChangeNotification object:self];
}

@end
