#import "FlashlightModule.h"
#import <AVFoundation/AVFoundation.h>

@interface FlashlightModule ()
@property (nonatomic, assign) BOOL torchActive;
@end

@implementation FlashlightModule

- (instancetype)init {
    self = [super initWithIdentifier:@"flashlight" displayName:@"Flashlight"];
    if (self) {
        NSDictionary *prefs = [NSDictionary dictionaryWithContentsOfFile:kPrefsPath];
        if (!prefs || prefs[@"ModuleEnabled_flashlight"] == nil) {
            [self setEnabled:YES];
        }
    }
    return self;
}

- (BOOL)isSupportedOnDevice {
    // Check if device has LED flash
    @try {
        Class AVCaptureDeviceClass = NSClassFromString(@"AVCaptureDevice");
        if (!AVCaptureDeviceClass) return NO;
        
        AVCaptureDevice *device = [AVCaptureDevice defaultDeviceWithMediaType:AVMediaTypeVideo];
        return device && [device hasTorch] && [device isTorchAvailable];
    }
    @catch (NSException *e) {
        NSLog(@"[IOS6ModernFeatures] FlashlightModule isSupportedOnDevice error: %@", e);
        return NO;
    }
}

- (void)activate {
    if (![self isSupportedOnDevice]) {
        NSLog(@"[IOS6ModernFeatures] FlashlightModule: Device does not support torch");
        return;
    }
    NSLog(@"[IOS6ModernFeatures] FlashlightModule ACTIVATED");
}

- (void)deactivate {
    [self setTorchOn:NO];
    NSLog(@"[IOS6ModernFeatures] FlashlightModule DEACTIVATED");
}

- (void)setTorchOn:(BOOL)on {
    if (![self isSupportedOnDevice]) return;
    
    @try {
        AVCaptureDevice *device = [AVCaptureDevice defaultDeviceWithMediaType:AVMediaTypeVideo];
        if ([device lockForConfiguration:nil]) {
            [device setTorchMode:on ? AVCaptureTorchModeOn : AVCaptureTorchModeOff];
            [device unlockForConfiguration];
            _torchActive = on;
        }
    }
    @catch (NSException *e) {
        NSLog(@"[IOS6ModernFeatures] FlashlightModule error: %@", e);
    }
}

- (void)toggleTorch {
    [self setTorchOn:!_torchActive];
}

@end