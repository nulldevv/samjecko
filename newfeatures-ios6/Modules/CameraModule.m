#import "CameraModule.h"
#import <AVFoundation/AVFoundation.h>
#import <UIKit/UIKit.h>

@implementation CameraModule

- (instancetype)init {
    self = [super initWithIdentifier:@"camera" displayName:NSLocalizedString(@"Camera", @"Camera module")];
    if (self) {
        NSDictionary *prefs = [NSDictionary dictionaryWithContentsOfFile:kPrefsPath];
        if (!prefs || prefs[@"ModuleEnabled_camera"] == nil) {
            [self setEnabled:YES];
        }
    }
    return self;
}

- (BOOL)isSupportedOnDevice {
    // Check if device has camera
    @try {
        Class AVCaptureDeviceClass = NSClassFromString(@"AVCaptureDevice");
        if (!AVCaptureDeviceClass) return NO;
        
        NSArray *devices = [AVCaptureDevice devices];
        BOOL hasVideoDevice = NO;
        for (AVCaptureDevice *device in devices) {
            if ([device hasMediaType:AVMediaTypeVideo]) {
                hasVideoDevice = YES;
                break;
            }
        }
        return hasVideoDevice;
    }
    @catch (NSException *e) {
        NSLog(@"[IOS6ModernFeatures] CameraModule isSupportedOnDevice error: %@", e);
        return NO;
    }
}

- (void)activate {
    // Prepare camera enhancements - this would hook UIImagePickerController or AVFoundation
    // For now, we log readiness and store state
    NSLog(@"[IOS6ModernFeatures] CameraModule activated - ready for camera enhancements");
    
    // Store enhancement state
    [[NSUserDefaults standardUserDefaults] setBool:YES forKey:@"IOS6ModernFeatures_CameraEnhanced"];
    [[NSUserDefaults standardUserDefaults] synchronize];
}

- (void)deactivate {
    [[NSUserDefaults standardUserDefaults] setBool:NO forKey:@"IOS6ModernFeatures_CameraEnhanced"];
    [[NSUserDefaults standardUserDefaults] synchronize];
    
    NSLog(@"[IOS6ModernFeatures] CameraModule deactivated");
}

@end