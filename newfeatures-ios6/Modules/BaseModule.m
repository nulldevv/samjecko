#import "BaseModule.h"

NSString *const kPrefsPath = @"/var/mobile/Library/Preferences/com.local.ios6modernfeatures.plist";

@implementation BaseModule

- (instancetype)initWithIdentifier:(NSString *)identifier displayName:(NSString *)displayName {
    self = [super init];
    if (self) {
        _identifier = identifier;
        _displayName = displayName;
        _enabled = [self readEnabledFromPrefs];
    }
    return self;
}

- (BOOL)readEnabledFromPrefs {
    NSDictionary *prefs = [NSDictionary dictionaryWithContentsOfFile:kPrefsPath];
    if (prefs) {
        NSNumber *val = prefs[[NSString stringWithFormat:@"ModuleEnabled_%@", _identifier]];
        if ([val isKindOfClass:[NSNumber class]]) {
            return [val boolValue];
        }
    }
    return NO;
}

- (BOOL)isEnabled {
    return _enabled;
}

- (void)setEnabled:(BOOL)enabled {
    _enabled = enabled;
    [self writeEnabledToPrefs:enabled];
}

- (void)writeEnabledToPrefs:(BOOL)enabled {
    NSMutableDictionary *prefs = [NSMutableDictionary dictionaryWithContentsOfFile:kPrefsPath];
    if (!prefs) {
        prefs = [NSMutableDictionary dictionary];
    }
    prefs[[NSString stringWithFormat:@"ModuleEnabled_%@", _identifier]] = @(enabled);
    [prefs writeToFile:kPrefsPath atomically:YES];
}

- (BOOL)isSupportedOnDevice {
    return YES;
}

- (void)activate {
    // Override in subclasses
}

- (void)deactivate {
    // Override in subclasses
}

@end