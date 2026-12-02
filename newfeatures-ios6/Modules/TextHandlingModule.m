#import "TextHandlingModule.h"
#import <UIKit/UIKit.h>
#import <Foundation/Foundation.h>

@implementation TextHandlingModule

- (instancetype)init {
    self = [super initWithIdentifier:@"texthandling" displayName:NSLocalizedString(@"Text Handling", @"Text handling module")];
    if (self) {
        NSDictionary *prefs = [NSDictionary dictionaryWithContentsOfFile:kPrefsPath];
        if (!prefs || prefs[@"ModuleEnabled_texthandling"] == nil) {
            [self setEnabled:YES];
        }
    }
    return self;
}

- (BOOL)isSupportedOnDevice {
    return YES; // Text handling enhancements work on all iOS 6 devices
}

- (void)activate {
    [self setupTextHandlingEnhancements];
}

- (void)deactivate {
    [self removeTextHandlingEnhancements];
}

- (void)setupTextHandlingEnhancements {
    // Hook UITextView and UITextField to add enhanced text manipulation
    // Features would include: better selection, copy/paste improvements, quick formatting
    
    // For now, we'll log that the module is active and ready for enhancement
    NSLog(@"[IOS6ModernFeatures] TextHandlingModule activated - ready for text manipulation enhancements");
    
    // Store enhancement state in preferences for consistency
    [[NSUserDefaults standardUserDefaults] setBool:YES forKey:@"IOS6ModernFeatures_TextHandlingEnhanced"];
    [[NSUserDefaults standardUserDefaults] synchronize];
}

- (void)removeTextHandlingEnhancements {
    [[NSUserDefaults standardUserDefaults] setBool:NO forKey:@"IOS6ModernFeatures_TextHandlingEnhanced"];
    [[NSUserDefaults standardUserDefaults] synchronize];
    
    NSLog(@"[IOS6ModernFeatures] TextHandlingModule deactivated");
}

@end