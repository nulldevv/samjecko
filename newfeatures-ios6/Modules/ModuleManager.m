#import "ModuleManager.h"
#import "TestModule.h"
#import "FlashlightModule.h"
#import "WiFiModule.h"
#import "BluetoothModule.h"
#import "ControlCenterModule.h"
#import "BatteryModule.h"
#import "KeyboardModule.h"
#import "TextHandlingModule.h"
#import "CameraModule.h"
#import "PrivacyModule.h"
#import "FileManagementModule.h"
#import "CallBlockingModule.h"
#import "ClipboardModule.h"
#import "BedtimeModule.h"

@interface ModuleManager ()
@property (nonatomic, strong) NSMutableArray *modules;
@property (nonatomic, assign) BOOL modulesRegistered;
@end

@implementation ModuleManager

+ (instancetype)sharedInstance {
    static ModuleManager *shared = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        shared = [[ModuleManager alloc] init];
    });
    return shared;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _modules = [NSMutableArray array];
        _modulesRegistered = NO;
        // Listen for preference changes from Settings app
        [[NSNotificationCenter defaultCenter] addObserver:self
                                                 selector:@selector(modulePreferenceChanged:)
                                                     name:@"IOS6ModernFeaturesModuleChanged"
                                                   object:nil];
    }
    return self;
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
    [super dealloc];
}

- (void)registerDefaultModules {
    if (_modulesRegistered) return;
    _modulesRegistered = YES;
    
    // Register modules lazily after dyld load completes
    [self registerModule:[[TestModule alloc] init]];
    [self registerModule:[[FlashlightModule alloc] init]];
    [self registerModule:[[WiFiModule alloc] init]];
    [self registerModule:[[BluetoothModule alloc] init]];
    [self registerModule:[[ControlCenterModule alloc] init]];
    [self registerModule:[[BatteryModule alloc] init]];
    [self registerModule:[[KeyboardModule alloc] init]];
    [self registerModule:[[TextHandlingModule alloc] init]];
    [self registerModule:[[CameraModule alloc] init]];
    [self registerModule:[[PrivacyModule alloc] init]];
    [self registerModule:[[FileManagementModule alloc] init]];
    [self registerModule:[[CallBlockingModule alloc] init]];
    [self registerModule:[[ClipboardModule alloc] init]];
    [self registerModule:[[BedtimeModule alloc] init]];
}

- (void)initialize {
    [self registerDefaultModules];
    
    NSLog(@"[IOS6ModernFeatures] ModuleManager initializing...");
    NSLog(@"[IOS6ModernFeatures] Module count: %lu", (unsigned long)_modules.count);
    
    // Activate enabled modules
    for (id<Module> module in _modules) {
        BOOL enabled = [module isEnabled];
        BOOL supported = [module isSupportedOnDevice];
        NSLog(@"[IOS6ModernFeatures] Module %@: enabled=%d, supported=%d", [module identifier], enabled, supported);
        if (enabled && supported) {
            [module activate];
            NSLog(@"[IOS6ModernFeatures] Activated module: %@", [module identifier]);
        } else if (!supported) {
            NSLog(@"[IOS6ModernFeatures] Module not supported on this device: %@", [module identifier]);
        } else if (!enabled) {
            NSLog(@"[IOS6ModernFeatures] Module disabled: %@", [module identifier]);
        }
    }
}

- (void)shutdown {
    NSLog(@"[IOS6ModernFeatures] ModuleManager shutting down...");
    for (id<Module> module in _modules) {
        if ([module isEnabled]) {
            [module deactivate];
        }
    }
}

- (void)modulePreferenceChanged:(NSNotification *)notification {
    NSString *identifier = notification.userInfo[@"identifier"];
    BOOL enabled = [notification.userInfo[@"enabled"] boolValue];
    
    id<Module> module = [self moduleForIdentifier:identifier];
    if (module) {
        BOOL supported = [module isSupportedOnDevice];
        NSLog(@"[IOS6ModernFeatures] Module preference changed: %@ enabled=%d supported=%d", identifier, enabled, supported);
        if (enabled && supported) {
            [module activate];
        } else {
            [module deactivate];
        }
    }
}

- (void)registerModule:(id<Module>)module {
    if (![_modules containsObject:module]) {
        [_modules addObject:module];
        NSLog(@"[IOS6ModernFeatures] Registered module: %@", [module identifier]);
    }
}

- (void)unregisterModule:(id<Module>)module {
    [_modules removeObject:module];
}

- (id<Module>)moduleForIdentifier:(NSString *)identifier {
    for (id<Module> module in _modules) {
        if ([[module identifier] isEqualToString:identifier]) {
            return module;
        }
    }
    return nil;
}

- (NSArray *)allModules {
    return [_modules copy];
}

- (NSArray *)enabledModules {
    return [_modules filteredArrayUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(id module, NSDictionary *bindings) {
        return [(id<Module>)module isEnabled];
    }]];
}

@end