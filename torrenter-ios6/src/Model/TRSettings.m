#import "TRSettings.h"
#import "TRCommon.h"

@implementation TRSettings

+ (instancetype)sharedSettings
{
    static TRSettings *shared;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        shared = [[TRSettings alloc] init];
        [shared load];
    });
    return shared;
}

- (instancetype)init
{
    self = [super init];
    if (self) {
        // Defaults matching LibreTorrent & iOS 6 standards
        _isDarkMode = NO;
        NSArray *paths = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES);
        NSString *docDir = [paths firstObject] ?: NSTemporaryDirectory();
        _downloadPath = [docDir stringByAppendingPathComponent:@"Downloads"];
        _maxActiveDownloads = 3;
        _maxActiveUploads = 3;
        _maxDownloadSpeedKB = 0;
        _maxUploadSpeedKB = 0;
        _listenPort = 6881;
        _wifiOnly = YES;
        _onlyWhenCharging = NO;
        _stopOnLowBattery = YES;
        _backgroundAudioKeepalive = YES;
        _localNotificationsEnabled = YES;
        _sequentialDownloadDefault = NO;
        _seedRatioLimit = 1.0;
        _stopWhenSeeded = NO;
    }
    return self;
}

- (void)load
{
    NSUserDefaults *defs = [NSUserDefaults standardUserDefaults];
    if ([defs objectForKey:@"TRIsDarkMode"]) {
        _isDarkMode = [defs boolForKey:@"TRIsDarkMode"];
    }
    if ([defs objectForKey:@"TRDownloadPath"]) {
        _downloadPath = [defs stringForKey:@"TRDownloadPath"];
    }
    if ([defs objectForKey:@"TRMaxActiveDownloads"]) {
        _maxActiveDownloads = [defs integerForKey:@"TRMaxActiveDownloads"];
    }
    if ([defs objectForKey:@"TRMaxActiveUploads"]) {
        _maxActiveUploads = [defs integerForKey:@"TRMaxActiveUploads"];
    }
    if ([defs objectForKey:@"TRMaxDownloadSpeedKB"]) {
        _maxDownloadSpeedKB = [defs integerForKey:@"TRMaxDownloadSpeedKB"];
    }
    if ([defs objectForKey:@"TRMaxUploadSpeedKB"]) {
        _maxUploadSpeedKB = [defs integerForKey:@"TRMaxUploadSpeedKB"];
    }
    if ([defs objectForKey:@"TRListenPort"]) {
        _listenPort = [defs integerForKey:@"TRListenPort"];
    }
    if ([defs objectForKey:@"TRWifiOnly"]) {
        _wifiOnly = [defs boolForKey:@"TRWifiOnly"];
    }
    if ([defs objectForKey:@"TROnlyWhenCharging"]) {
        _onlyWhenCharging = [defs boolForKey:@"TROnlyWhenCharging"];
    }
    if ([defs objectForKey:@"TRStopOnLowBattery"]) {
        _stopOnLowBattery = [defs boolForKey:@"TRStopOnLowBattery"];
    }
    if ([defs objectForKey:@"TRBackgroundAudioKeepalive"]) {
        _backgroundAudioKeepalive = [defs boolForKey:@"TRBackgroundAudioKeepalive"];
    }
    if ([defs objectForKey:@"TRLocalNotificationsEnabled"]) {
        _localNotificationsEnabled = [defs boolForKey:@"TRLocalNotificationsEnabled"];
    }
    if ([defs objectForKey:@"TRSequentialDownloadDefault"]) {
        _sequentialDownloadDefault = [defs boolForKey:@"TRSequentialDownloadDefault"];
    }
    if ([defs objectForKey:@"TRSeedRatioLimit"]) {
        _seedRatioLimit = [defs doubleForKey:@"TRSeedRatioLimit"];
    }
    if ([defs objectForKey:@"TRStopWhenSeeded"]) {
        _stopWhenSeeded = [defs boolForKey:@"TRStopWhenSeeded"];
    }

    // Ensure download directory exists
    [[NSFileManager defaultManager] createDirectoryAtPath:_downloadPath withIntermediateDirectories:YES attributes:nil error:NULL];
}

- (void)save
{
    NSUserDefaults *defs = [NSUserDefaults standardUserDefaults];
    [defs setBool:_isDarkMode forKey:@"TRIsDarkMode"];
    [defs setObject:_downloadPath forKey:@"TRDownloadPath"];
    [defs setInteger:_maxActiveDownloads forKey:@"TRMaxActiveDownloads"];
    [defs setInteger:_maxActiveUploads forKey:@"TRMaxActiveUploads"];
    [defs setInteger:_maxDownloadSpeedKB forKey:@"TRMaxDownloadSpeedKB"];
    [defs setInteger:_maxUploadSpeedKB forKey:@"TRMaxUploadSpeedKB"];
    [defs setInteger:_listenPort forKey:@"TRListenPort"];
    [defs setBool:_wifiOnly forKey:@"TRWifiOnly"];
    [defs setBool:_onlyWhenCharging forKey:@"TROnlyWhenCharging"];
    [defs setBool:_stopOnLowBattery forKey:@"TRStopOnLowBattery"];
    [defs setBool:_backgroundAudioKeepalive forKey:@"TRBackgroundAudioKeepalive"];
    [defs setBool:_localNotificationsEnabled forKey:@"TRLocalNotificationsEnabled"];
    [defs setBool:_sequentialDownloadDefault forKey:@"TRSequentialDownloadDefault"];
    [defs setDouble:_seedRatioLimit forKey:@"TRSeedRatioLimit"];
    [defs setBool:_stopWhenSeeded forKey:@"TRStopWhenSeeded"];
    [defs synchronize];

    [[NSNotificationCenter defaultCenter] postNotificationName:TRSettingsDidChangeNotification object:self];
}

@end
