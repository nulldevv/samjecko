#import "BatteryModule.h"
#import <UIKit/UIKit.h>

@implementation BatteryModule {
    BOOL _lowPowerModeEnabled;
}

- (instancetype)init {
    self = [super initWithIdentifier:@"battery" displayName:NSLocalizedString(@"Battery", @"Battery module")];
    if (self) {
        NSDictionary *prefs = [NSDictionary dictionaryWithContentsOfFile:kPrefsPath];
        if (!prefs || prefs[@"ModuleEnabled_battery"] == nil) {
            [self setEnabled:YES];
        }
        
        // Load low power mode state from preferences
        _lowPowerModeEnabled = [[NSUserDefaults standardUserDefaults] boolForKey:@"IOS6ModernFeatures_Battery_LowPowerMode"];
        if (!prefs) {
            _lowPowerModeEnabled = NO; // Default to off
        }
    }
    return self;
}

- (BOOL)isSupportedOnDevice {
    return YES; // All iOS devices support battery monitoring
}

- (void)activate {
    [self startMonitoring];
}

- (void)deactivate {
    [self stopMonitoring];
}

- (float)batteryLevel {
    return [[UIDevice currentDevice] batteryLevel];
}

- (int)batteryState {
    return [[UIDevice currentDevice] batteryState];
}

- (BOOL)isLowPowerModeEnabled {
    return _lowPowerModeEnabled;
}

- (void)setLowPowerModeEnabled:(BOOL)enabled {
    _lowPowerModeEnabled = enabled;
    [[NSUserDefaults standardUserDefaults] setBool:enabled forKey:@"IOS6ModernFeatures_Battery_LowPowerMode"];
    [[NSUserDefaults standardUserDefaults] synchronize];
    
    // Post notification for any observers (like Control Center) to update UI
    [[NSNotificationCenter defaultCenter] postNotificationName:@"IOS6ModernFeaturesBatteryLowPowerModeChanged" object:nil];
}

- (void)startMonitoring {
    [[UIDevice currentDevice] setBatteryMonitoringEnabled:YES];
}

- (void)stopMonitoring {
    [[UIDevice currentDevice] setBatteryMonitoringEnabled:NO];
}

@end