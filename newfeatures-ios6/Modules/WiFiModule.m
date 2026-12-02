#import "WiFiModule.h"
#import <objc/runtime.h>

@interface WiFiModule ()
@property (nonatomic, assign) BOOL wifiWasEnabled;
@end

@implementation WiFiModule

- (instancetype)init {
    self = [super initWithIdentifier:@"wifi" displayName:@"Wi-Fi Toggle"];
    if (self) {
        NSDictionary *prefs = [NSDictionary dictionaryWithContentsOfFile:kPrefsPath];
        if (!prefs || prefs[@"ModuleEnabled_wifi"] == nil) {
            [self setEnabled:YES];
        }
    }
    return self;
}

- (BOOL)isSupportedOnDevice {
    // Check if MobileWiFi framework is available and has required classes
    @try {
        Class WiFiManagerClient = NSClassFromString(@"WiFiManagerClient");
        return WiFiManagerClient != nil;
    }
    @catch (NSException *e) {
        NSLog(@"[IOS6ModernFeatures] WiFiModule isSupportedOnDevice error: %@", e);
        return NO;
    }
}

- (void)activate {
    if (![self isSupportedOnDevice]) {
        NSLog(@"[IOS6ModernFeatures] WiFiModule: MobileWiFi framework not available");
        return;
    }
    NSLog(@"[IOS6ModernFeatures] WiFiModule ACTIVATED");
}

- (void)deactivate {
    // Restore previous state if needed
    NSLog(@"[IOS6ModernFeatures] WiFiModule DEACTIVATED");
}

- (BOOL)getWiFiEnabled {
    Class WiFiManagerClient = NSClassFromString(@"WiFiManagerClient");
    if (!WiFiManagerClient) return NO;
    
    // Try to get shared instance
    id sharedInstance = nil;
    if ([WiFiManagerClient respondsToSelector:@selector(sharedInstance)]) {
        sharedInstance = [WiFiManagerClient performSelector:@selector(sharedInstance)];
    } else if ([WiFiManagerClient respondsToSelector:@selector(sharedManager)]) {
        sharedInstance = [WiFiManagerClient performSelector:@selector(sharedManager)];
    }
    
    if (!sharedInstance) return NO;
    
    // Try to get enabled state using valueForKey: which returns NSNumber for BOOL properties
    id result = nil;
    if ([sharedInstance respondsToSelector:@selector(enabled)]) {
        result = [sharedInstance valueForKey:@"enabled"];
    } else if ([sharedInstance respondsToSelector:@selector(isEnabled)]) {
        result = [sharedInstance valueForKey:@"enabled"];
    } else if ([sharedInstance respondsToSelector:@selector(getEnabled)]) {
        result = [sharedInstance valueForKey:@"enabled"];
    }
    
    if ([result isKindOfClass:[NSNumber class]]) {
        return [result boolValue];
    }
    
    return NO;
}

- (void)setWiFiEnabled:(BOOL)enabled {
    Class WiFiManagerClient = NSClassFromString(@"WiFiManagerClient");
    if (!WiFiManagerClient) return;
    
    id sharedInstance = nil;
    if ([WiFiManagerClient respondsToSelector:@selector(sharedInstance)]) {
        sharedInstance = [WiFiManagerClient performSelector:@selector(sharedInstance)];
    } else if ([WiFiManagerClient respondsToSelector:@selector(sharedManager)]) {
        sharedInstance = [WiFiManagerClient performSelector:@selector(sharedManager)];
    }
    
    if (!sharedInstance) return;
    
    // Use setValue:forKey: which properly handles BOOL via KVC
    if ([sharedInstance respondsToSelector:@selector(setEnabled:)]) {
        [sharedInstance setValue:@(enabled) forKey:@"enabled"];
    } else if ([sharedInstance respondsToSelector:@selector(setWiFiEnabled:)]) {
        [sharedInstance setValue:@(enabled) forKey:@"wiFiEnabled"];
    } else if ([sharedInstance respondsToSelector:@selector(setPowerState:)]) {
        [sharedInstance setValue:@(enabled ? 1 : 0) forKey:@"powerState"];
    }
}

- (void)toggleWiFi {
    BOOL current = [self getWiFiEnabled];
    [self setWiFiEnabled:!current];
}

@end