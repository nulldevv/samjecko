#import "BluetoothModule.h"
#import <objc/runtime.h>

@interface BluetoothModule ()
@property (nonatomic, assign) BOOL bluetoothWasEnabled;
@end

@implementation BluetoothModule

- (instancetype)init {
    self = [super initWithIdentifier:@"bluetooth" displayName:@"Bluetooth Toggle"];
    if (self) {
        NSDictionary *prefs = [NSDictionary dictionaryWithContentsOfFile:kPrefsPath];
        if (!prefs || prefs[@"ModuleEnabled_bluetooth"] == nil) {
            [self setEnabled:YES];
        }
    }
    return self;
}

- (BOOL)isSupportedOnDevice {
    // Check if BluetoothManager framework is available and has required classes
    @try {
        Class BluetoothManager = NSClassFromString(@"BluetoothManager");
        return BluetoothManager != nil;
    }
    @catch (NSException *e) {
        NSLog(@"[IOS6ModernFeatures] BluetoothModule isSupportedOnDevice error: %@", e);
        return NO;
    }
}

- (void)activate {
    if (![self isSupportedOnDevice]) {
        NSLog(@"[IOS6ModernFeatures] BluetoothModule: BluetoothManager framework not available");
        return;
    }
    NSLog(@"[IOS6ModernFeatures] BluetoothModule ACTIVATED");
}

- (void)deactivate {
    // Restore previous state if needed
    NSLog(@"[IOS6ModernFeatures] BluetoothModule DEACTIVATED");
}

- (BOOL)getBluetoothEnabled {
    Class BluetoothManager = NSClassFromString(@"BluetoothManager");
    if (!BluetoothManager) return NO;
    
    // Try to get shared instance
    id sharedInstance = nil;
    if ([BluetoothManager respondsToSelector:@selector(sharedInstance)]) {
        sharedInstance = [BluetoothManager performSelector:@selector(sharedInstance)];
    }
    
    if (!sharedInstance) return NO;
    
    // Try to get powered state using valueForKey: which returns NSNumber for BOOL properties
    id result = [sharedInstance valueForKey:@"powered"];
    
    if ([result isKindOfClass:[NSNumber class]]) {
        return [result boolValue];
    }
    
    return NO;
}

- (void)setBluetoothEnabled:(BOOL)enabled {
    Class BluetoothManager = NSClassFromString(@"BluetoothManager");
    if (!BluetoothManager) return;
    
    id sharedInstance = nil;
    if ([BluetoothManager respondsToSelector:@selector(sharedInstance)]) {
        sharedInstance = [BluetoothManager performSelector:@selector(sharedInstance)];
    }
    
    if (!sharedInstance) return;
    
    // Use setValue:forKey: which properly handles BOOL via KVC
    if ([sharedInstance respondsToSelector:@selector(setPowerState:)]) {
        [sharedInstance setValue:@(enabled ? 1 : 0) forKey:@"powerState"];
    }
}

- (void)toggleBluetooth {
    BOOL current = [self getBluetoothEnabled];
    [self setBluetoothEnabled:!current];
}

@end