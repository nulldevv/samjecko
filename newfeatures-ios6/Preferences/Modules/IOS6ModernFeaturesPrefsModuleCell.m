#import "IOS6ModernFeaturesPrefsModuleCell.h"
#import <AVFoundation/AVFoundation.h>

@implementation IOS6ModernFeaturesPrefsModuleCell

- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuseIdentifier {
    self = [super initWithStyle:style reuseIdentifier:reuseIdentifier];
    if (self) {
        self.accessoryView = nil;
        self.backgroundColor = [UIColor clearColor];
        self.contentView.backgroundColor = [UIColor clearColor];
    }
    return self;
}

- (void)configureWithIdentifier:(NSString *)identifier displayName:(NSString *)displayName target:(id)target action:(SEL)action {
    self.textLabel.text = displayName;
    self.textLabel.font = [UIFont systemFontOfSize:17];
    self.textLabel.textColor = [UIColor blackColor];
    self.detailTextLabel.text = nil;
    
    // Check if supported (for flashlight)
    BOOL supported = YES;
    if ([identifier isEqualToString:@"flashlight"]) {
        Class AVCaptureDeviceClass = NSClassFromString(@"AVCaptureDevice");
        if (AVCaptureDeviceClass) {
            AVCaptureDevice *device = [AVCaptureDevice defaultDeviceWithMediaType:AVMediaTypeVideo];
            supported = device && [device hasTorch] && [device isTorchAvailable];
        } else {
            supported = NO;
        }
    }
    
    if (!supported) {
        self.detailTextLabel.text = NSLocalizedString(@"Not Supported", @"Device not supported");
        self.detailTextLabel.textColor = [UIColor lightGrayColor];
        self.detailTextLabel.font = [UIFont systemFontOfSize:14];
        self.accessoryView = nil;
        self.userInteractionEnabled = NO;
        self.alpha = 0.5;
        return;
    }
    
    self.alpha = 1.0;
    self.userInteractionEnabled = YES;
    
    // Create switch
    UISwitch *switchControl = [[UISwitch alloc] initWithFrame:CGRectZero];
    switchControl.on = [[NSUserDefaults standardUserDefaults] boolForKey:[NSString stringWithFormat:@"ModuleEnabled_%@", identifier]];
    switchControl.accessibilityIdentifier = identifier;
    [switchControl addTarget:target action:action forControlEvents:UIControlEventValueChanged];
    
    self.accessoryView = switchControl;
}

@end