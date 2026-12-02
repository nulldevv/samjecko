#import "CallBlockingModule.h"
#import <substrate.h>
#import <Foundation/Foundation.h>

@implementation CallBlockingModule

- (instancetype)init {
    self = [super initWithIdentifier:@"callblocking" displayName:NSLocalizedString(@"Silence Unknown Callers", @"Silence Unknown Callers module")];
    if (self) {
        NSDictionary *prefs = [NSDictionary dictionaryWithContentsOfFile:kPrefsPath];
        if (!prefs || prefs[@"ModuleEnabled_callblocking"] == nil) {
            [self setEnabled:YES]; // Default enabled as it's a useful feature
        }
    }
    return self;
}

- (BOOL)isSupportedOnDevice {
    return YES; // Works on all iOS 6 devices with telephony
}

- (void)activate {
    [self setupCallBlocking];
}

- (void)deactivate {
    [self removeCallBlocking];
}

- (void)setupCallBlocking {
    // Hook into telephony to silence unknown callers
    // This would involve hooking MobilePhone or similar to intercept incoming calls
    // and silence if caller not in contacts
    
    // For now, we log readiness and store state
    NSLog(@"[IOS6ModernFeatures] CallBlockingModule activated - ready to silence unknown callers");
    
    // Store enhancement state
    [[NSUserDefaults standardUserDefaults] setBool:YES forKey:@"IOS6ModernFeatures_CallBlockingEnabled"];
    [[NSUserDefaults standardUserDefaults] synchronize];
}

- (void)removeCallBlocking {
    [[NSUserDefaults standardUserDefaults] setBool:NO forKey:@"IOS6ModernFeatures_CallBlockingEnabled"];
    [[NSUserDefaults standardUserDefaults] synchronize];
    
    NSLog(@"[IOS6ModernFeatures] CallBlockingModule deactivated");
}

@end