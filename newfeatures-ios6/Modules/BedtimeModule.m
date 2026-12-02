#import "BedtimeModule.h"

@implementation BedtimeModule

- (instancetype)init {
    self = [super initWithIdentifier:@"bedtime" displayName:NSLocalizedString(@"Bedtime Schedule", @"Bedtime module")];
    if (self) {
        NSDictionary *prefs = [NSDictionary dictionaryWithContentsOfFile:kPrefsPath];
        if (!prefs || prefs[@"ModuleEnabled_bedtime"] == nil) {
            [self setEnabled:YES];
        }
    }
    return self;
}

- (BOOL)isSupportedOnDevice {
    return YES; // Bedtime/Schedule features can be implemented on all iOS 6 devices
}

- (void)activate {
    [self setupBedtimeFeatures];
}

- (void)deactivate {
    [self removeBedtimeFeatures];
}

- (void)setupBedtimeFeatures {
    // Hook Clock app or system alarms to implement bedtime scheduling
    // For now, we log readiness and store state
    NSLog(@"[IOS6ModernFeatures] BedtimeModule activated - ready for bedtime scheduling features");
    
    // Store enhancement state
    [[NSUserDefaults standardUserDefaults] setBool:YES forKey:@"IOS6ModernFeatures_BedtimeEnabled"];
    [[NSUserDefaults standardUserDefaults] synchronize];
}

- (void)removeBedtimeFeatures {
    [[NSUserDefaults standardUserDefaults] setBool:NO forKey:@"IOS6ModernFeatures_BedtimeEnabled"];
    [[NSUserDefaults standardUserDefaults] synchronize];
    
    NSLog(@"[IOS6ModernFeatures] BedtimeModule deactivated");
}

@end