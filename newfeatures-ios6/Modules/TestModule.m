#import "TestModule.h"

@implementation TestModule

- (instancetype)init {
    self = [super initWithIdentifier:@"test" displayName:@"Test Module"];
    if (self) {
        // Default enabled for testing
        NSDictionary *prefs = [NSDictionary dictionaryWithContentsOfFile:kPrefsPath];
        if (!prefs || prefs[@"ModuleEnabled_test"] == nil) {
            [self setEnabled:YES];
        }
    }
    return self;
}

- (BOOL)isSupportedOnDevice {
    return YES;
}

- (void)activate {
    NSLog(@"[IOS6ModernFeatures] TestModule ACTIVATED - infrastructure working!");
}

- (void)deactivate {
    NSLog(@"[IOS6ModernFeatures] TestModule DEACTIVATED");
}

@end