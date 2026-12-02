#import "ControlCenterModule.h"
#import <UIKit/UIKit.h>
#import <AVFoundation/AVFoundation.h>
#import "ModuleManager.h"
#import "FlashlightModule.h"
#import "BatteryModule.h"
extern NSString *const kPrefsPath;

// Private API declarations
@interface UIWindow (Private)
- (void)_setRotation:(double)rotation;
@end

@interface SBUIController : NSObject
+ (id)sharedInstance;
- (void)setScreenBrightness:(float)brightness;
- (float)screenBrightness;
@end

// Forward declaration
@interface CCControlCenterView : UIView <UIGestureRecognizerDelegate>
@property (nonatomic, assign) id<Module> flashlightModule;
@property (nonatomic, assign) id<Module> bluetoothModule;
@property (nonatomic, assign) id<Module> wifiModule;
@property (nonatomic, assign) id<Module> batteryModule;
- (instancetype)initWithFrame:(CGRect)frame flashlightModule:(id)flashlightModule bluetoothModule:(id)bluetoothModule wifiModule:(id)wifiModule batteryModule:(id)batteryModule;
- (void)show;
- (void)hide;
@end

@implementation CCControlCenterView {
    BOOL _isVisible;
    UIView *_backgroundView;
    UIView *_panelView;
    UISlider *_brightnessSlider;
    UIButton *_flashlightButton;
    UIButton *_bluetoothButton;
    UIButton *_wifiButton;
    UIButton *_dndButton;
    UIButton *_airplaneButton;
    UIButton *_rotationLockButton;
    UILabel *_batteryLabel;
    UIPanGestureRecognizer *_dismissGesture;
}

// Constants
static NSString *const kBatteryCharging = @"Charging";
static NSString *const kBatteryFull = @"Full";
static NSString *const kBatteryUnplugged = @"Unplugged";
static NSString *const kBatteryUnknown = @"Unknown";
static const float kLowPowerThreshold = 0.20;

- (instancetype)initWithFrame:(CGRect)frame flashlightModule:(id)flModule bluetoothModule:(id)btModule wifiModule:(id)wifiModule batteryModule:(id)batModule {
    self = [super initWithFrame:frame];
    if (self) {
        _flashlightModule = flModule;
        _bluetoothModule = btModule;
        _wifiModule = wifiModule;
        _batteryModule = batModule;
        _isVisible = NO;
        [self setupView];
    }
    return self;
}

- (void)setupView {
    self.backgroundColor = [UIColor clearColor];
    self.userInteractionEnabled = YES;
    self.clipsToBounds = NO;
    
    // Dismiss gesture - tap outside panel
    UITapGestureRecognizer *tapGesture = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(handleBackgroundTap:)];
    tapGesture.delegate = self;
    [self addGestureRecognizer:tapGesture];
    [tapGesture release];
    
    // Swipe down to dismiss
    _dismissGesture = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(handlePanGesture:)];
    _dismissGesture.delegate = self;
    [self addGestureRecognizer:_dismissGesture];
    [_dismissGesture release];
    
    // Background dimming view
    _backgroundView = [[UIView alloc] initWithFrame:self.bounds];
    _backgroundView.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.4];
    _backgroundView.alpha = 0.0;
    _backgroundView.userInteractionEnabled = YES;
    [self addSubview:_backgroundView];
    [_backgroundView release];
    
    // Main panel - iOS 6 skeuomorphic style
    CGFloat panelHeight = 320.0; // Increased height for battery info
    CGFloat panelWidth = self.bounds.size.width;
    CGFloat startY = self.bounds.size.height;
    _panelView = [[UIView alloc] initWithFrame:CGRectMake(0, startY, panelWidth, panelHeight)];
    _panelView.backgroundColor = [UIColor colorWithPatternImage:[UIImage imageNamed:@"CCBackground"]];
    if (!_panelView.backgroundColor) {
        // Fallback: linen texture simulation
        _panelView.backgroundColor = [UIColor colorWithRed:0.85 green:0.85 blue:0.88 alpha:1.0];
    }
    _panelView.layer.cornerRadius = 0;
    _panelView.clipsToBounds = YES;
    [self addSubview:_panelView];
    [_panelView release];
    
    // Top grabber indicator
    UIView *grabber = [[UIView alloc] initWithFrame:CGRectMake((panelWidth - 40)/2, 8, 40, 5)];
    grabber.backgroundColor = [UIColor colorWithWhite:0.4 alpha:0.6];
    grabber.layer.cornerRadius = 2.5;
    [_panelView addSubview:grabber];
    [grabber release];
    
    // Title
    UILabel *titleLabel = [[UILabel alloc] initWithFrame:CGRectMake(0, 18, panelWidth, 20)];
    titleLabel.text = NSLocalizedString(@"Control Center", @"Control Center title");
    titleLabel.font = [UIFont boldSystemFontOfSize:14];
    titleLabel.textColor = [UIColor colorWithWhite:0.2 alpha:1.0];
    titleLabel.textAlignment = NSTextAlignmentCenter;
    titleLabel.backgroundColor = [UIColor clearColor];
    [_panelView addSubview:titleLabel];
    [titleLabel release];
    
    // Brightness slider
    UILabel *brightnessLabel = [[UILabel alloc] initWithFrame:CGRectMake(20, 45, 100, 20)];
    brightnessLabel.text = NSLocalizedString(@"Brightness", @"Brightness label");
    brightnessLabel.font = [UIFont systemFontOfSize:13];
    brightnessLabel.textColor = [UIColor colorWithWhite:0.2 alpha:1.0];
    brightnessLabel.backgroundColor = [UIColor clearColor];
    [_panelView addSubview:brightnessLabel];
    [brightnessLabel release];
    
    _brightnessSlider = [[UISlider alloc] initWithFrame:CGRectMake(20, 68, panelWidth - 40, 30)];
    _brightnessSlider.minimumValue = 0.0;
    _brightnessSlider.maximumValue = 1.0;
    _brightnessSlider.value = [self currentBrightness];
    [_brightnessSlider addTarget:self action:@selector(brightnessChanged:) forControlEvents:UIControlEventValueChanged];
    // iOS 6 style slider
    _brightnessSlider.minimumTrackTintColor = [UIColor colorWithRed:0.0 green:0.48 blue:1.0 alpha:1.0];
    _brightnessSlider.maximumTrackTintColor = [UIColor colorWithWhite:0.7 alpha:1.0];
    [_panelView addSubview:_brightnessSlider];
    [_brightnessSlider release];
    
    // Buttons row 1: Flashlight, Bluetooth, WiFi, Do Not Disturb
    CGFloat buttonSize = 64.0;
    CGFloat buttonSpacing = (panelWidth - 4 * buttonSize) / 5;
    CGFloat buttonY = 110;
    
    // Flashlight button
    _flashlightButton = [self createToggleButton:CGRectMake(buttonSpacing, buttonY, buttonSize, buttonSize)
                                          iconName:@"CCFlashlight"
                                           title:NSLocalizedString(@"Flashlight", @"Flashlight button")
                                         selector:@selector(flashlightTapped:)];
    _flashlightButton.selected = NO;
    [_panelView addSubview:_flashlightButton];
    [_flashlightButton release];
    
    // Bluetooth button
    _bluetoothButton = [self createToggleButton:CGRectMake(buttonSpacing * 2 + buttonSize, buttonY, buttonSize, buttonSize)
                                         iconName:@"CCBluetooth"
                                          title:NSLocalizedString(@"Bluetooth", @"Bluetooth button")
                                        selector:@selector(bluetoothTapped:)];
    _bluetoothButton.selected = NO;
    [_panelView addSubview:_bluetoothButton];
    [_bluetoothButton release];
    
    // WiFi button
    _wifiButton = [self createToggleButton:CGRectMake(buttonSpacing * 3 + buttonSize * 2, buttonY, buttonSize, buttonSize)
                                     iconName:@"CCWiFi"
                                      title:NSLocalizedString(@"Wi-Fi", @"WiFi button")
                                    selector:@selector(wifiTapped:)];
    _wifiButton.selected = NO;
    [_panelView addSubview:_wifiButton];
    [_wifiButton release];
    
    // Do Not Disturb button
    _dndButton = [self createToggleButton:CGRectMake(buttonSpacing * 4 + buttonSize * 3, buttonY, buttonSize, buttonSize)
                                     iconName:@"CCDND"
                                      title:NSLocalizedString(@"Do Not Disturb", @"DND button")
                                    selector:@selector(dndTapped:)];
    _dndButton.selected = NO;
    [_panelView addSubview:_dndButton];
    [_dndButton release];
    
    // Buttons row 2: Airplane Mode, Rotation Lock, Battery
    CGFloat buttonY2 = buttonY + buttonSize + 16;
    
    UIButton *airplaneButton = [self createToggleButton:CGRectMake(buttonSpacing, buttonY2, buttonSize, buttonSize)
                                                iconName:@"CCAirplane"
                                                 title:NSLocalizedString(@"Airplane Mode", @"Airplane button")
                                               selector:@selector(airplaneTapped:)];
    [_panelView addSubview:airplaneButton];
    [airplaneButton release];
    
    UIButton *rotationLockButton = [self createToggleButton:CGRectMake(buttonSpacing * 2 + buttonSize, buttonY2, buttonSize, buttonSize)
                                                   iconName:@"CCRotationLock"
                                                    title:NSLocalizedString(@"Rotation Lock", @"Rotation lock button")
                                                  selector:@selector(rotationLockTapped:)];
    [_panelView addSubview:rotationLockButton];
    [rotationLockButton release];
    
    // Battery label
    _batteryLabel = [[UILabel alloc] initWithFrame:CGRectMake(buttonSpacing * 3 + buttonSize * 2, buttonY2, buttonSize, buttonSize)];
    _batteryLabel.font = [UIFont systemFontOfSize:12];
    _batteryLabel.textAlignment = NSTextAlignmentCenter;
    _batteryLabel.textColor = [UIColor colorWithWhite:0.2 alpha:1.0];
    _batteryLabel.backgroundColor = [UIColor clearColor];
    [_panelView addSubview:_batteryLabel];
    [_batteryLabel release];
    
    // Add observer for low power mode changes
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(lowPowerModeChanged:) name:@"IOS6ModernFeaturesBatteryLowPowerModeChanged" object:nil];
    
    // Update initial states
    [self updateButtonStates];
    [self updateBatteryInfo];
}

- (UIButton *)createToggleButton:(CGRect)frame iconName:(NSString *)iconName title:(NSString *)title selector:(SEL)selector {
    UIButton *button = [UIButton buttonWithType:UIButtonTypeCustom];
    button.frame = frame;
    button.backgroundColor = [UIColor colorWithWhite:0.9 alpha:0.8];
    button.layer.cornerRadius = 8.0;
    button.layer.borderWidth = 1.0;
    button.layer.borderColor = [UIColor colorWithWhite:0.6 alpha:0.5].CGColor;
    [button addTarget:self action:selector forControlEvents:UIControlEventTouchUpInside];
    button.titleLabel.font = [UIFont systemFontOfSize:10];
    button.titleLabel.textAlignment = NSTextAlignmentCenter;
    [button setTitleColor:[UIColor colorWithWhite:0.2 alpha:1.0] forState:UIControlStateNormal];
    [button setTitleColor:[UIColor whiteColor] forState:UIControlStateSelected];
    [button setTitle:title forState:UIControlStateNormal];
    
    // Try to load custom icon, fallback to system
    UIImage *icon = [UIImage imageNamed:iconName];
    if (icon) {
        [button setImage:icon forState:UIControlStateNormal];
        [button setImage:[self tintedImage:icon withColor:[UIColor whiteColor]] forState:UIControlStateSelected];
        button.imageEdgeInsets = UIEdgeInsetsMake(8, (frame.size.width - 24)/2, 30, (frame.size.width - 24)/2);
    } else {
        button.titleEdgeInsets = UIEdgeInsetsMake(frame.size.height - 18, -frame.size.width, 0, 0);
    }
    
    return button;
}

- (UIImage *)tintedImage:(UIImage *)image withColor:(UIColor *)color {
    UIGraphicsBeginImageContextWithOptions(image.size, NO, image.scale);
    CGContextRef context = UIGraphicsGetCurrentContext();
    CGContextTranslateCTM(context, 0, image.size.height);
    CGContextScaleCTM(context, 1.0, -1.0);
    CGContextSetBlendMode(context, kCGBlendModeNormal);
    CGRect rect = CGRectMake(0, 0, image.size.width, image.size.height);
    CGContextClipToMask(context, rect, image.CGImage);
    [color setFill];
    CGContextFillRect(context, rect);
    UIImage *newImage = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return newImage;
}

- (void)updateButtonStates {
    _flashlightButton.selected = _flashlightModule && [_flashlightModule respondsToSelector:@selector(torchActive)] ? [(FlashlightModule *)_flashlightModule torchActive] : NO;
    _bluetoothButton.selected = _bluetoothModule && [_bluetoothModule isEnabled];
    _wifiButton.selected = _wifiModule && [_wifiModule isEnabled];
    // DND state would need SpringBoard private API
    _dndButton.selected = NO; // Placeholder
    ((UIButton *)[_panelView.subviews objectAtIndex:8]).selected = NO; // Airplane mode placeholder
    ((UIButton *)[_panelView.subviews objectAtIndex:9]).selected = NO; // Rotation lock placeholder
}

- (void)updateBatteryInfo {
    if (_batteryModule && [_batteryModule respondsToSelector:@selector(batteryLevel)]) {
        float batteryLevel = [(BatteryModule *)_batteryModule batteryLevel];
        int batteryState = [(BatteryModule *)_batteryModule batteryState];
        
        // Format battery percentage
        NSString *batteryText = [NSString stringWithFormat:@"%.0f%%", batteryLevel * 100];
        
        // Add charging state
        switch (batteryState) {
            case UIDeviceBatteryStateCharging:
                batteryText = [batteryText stringByAppendingString:kBatteryCharging];
                break;
            case UIDeviceBatteryStateFull:
                batteryText = [batteryText stringByAppendingString:kBatteryFull];
                break;
            case UIDeviceBatteryStateUnplugged:
                batteryText = [batteryText stringByAppendingString:kBatteryUnplugged];
                break;
            case UIDeviceBatteryStateUnknown:
            default:
                batteryText = [batteryText stringByAppendingString:kBatteryUnknown];
                break;
        }
        
        _batteryLabel.text = batteryText;
        
        // Set color based on battery level
        if (batteryLevel < kLowPowerThreshold) {
            _batteryLabel.textColor = [UIColor redColor];
        } else {
            _batteryLabel.textColor = [UIColor colorWithWhite:0.2 alpha:1.0];
        }
    }
}

- (float)currentBrightness {
    Class SBUIControllerClass = NSClassFromString(@"SBUIController");
    if (SBUIControllerClass) {
        id shared = [SBUIControllerClass sharedInstance];
        if ([shared respondsToSelector:@selector(screenBrightness)]) {
            return [shared screenBrightness];
        }
    }
    return 0.5;
}

- (void)brightnessChanged:(UISlider *)sender {
    Class SBUIControllerClass = NSClassFromString(@"SBUIController");
    if (SBUIControllerClass) {
        id shared = [SBUIControllerClass sharedInstance];
        if ([shared respondsToSelector:@selector(setScreenBrightness:)]) {
            [shared setScreenBrightness:sender.value];
        }
    }
}

- (void)flashlightTapped:(UIButton *)sender {
    sender.selected = !sender.selected;
    if (_flashlightModule && [_flashlightModule respondsToSelector:@selector(toggleTorch)]) {
        [(FlashlightModule *)_flashlightModule toggleTorch];
    }
}

- (void)bluetoothTapped:(UIButton *)sender {
    sender.selected = !sender.selected;
    if (_bluetoothModule && [_bluetoothModule respondsToSelector:@selector(setEnabled:)]) {
        [_bluetoothModule setEnabled:sender.selected];
        [[NSNotificationCenter defaultCenter] postNotificationName:@"IOS6ModernFeaturesModuleChanged" object:nil userInfo:@{@"identifier": @"bluetooth", @"enabled": @(sender.selected)}];
    }
}

- (void)wifiTapped:(UIButton *)sender {
    sender.selected = !sender.selected;
    if (_wifiModule && [_wifiModule respondsToSelector:@selector(setEnabled:)]) {
        [_wifiModule setEnabled:sender.selected];
        [[NSNotificationCenter defaultCenter] postNotificationName:@"IOS6ModernFeaturesModuleChanged" object:nil userInfo:@{@"identifier": @"wifi", @"enabled": @(sender.selected)}];
    }
}

- (void)dndTapped:(UIButton *)sender {
    sender.selected = !sender.selected;
    // DND would need SpringBoard private API - placeholder
    NSLog(@"[IOS6ModernFeatures] DND toggled: %@", sender.selected ? @"ON" : @"OFF");
}

- (void)airplaneTapped:(UIButton *)sender {
    sender.selected = !sender.selected;
    NSLog(@"[IOS6ModernFeatures] Airplane mode toggled: %@", sender.selected ? @"ON" : @"OFF");
}

- (void)rotationLockTapped:(UIButton *)sender {
    sender.selected = !sender.selected;
    NSLog(@"[IOS6ModernFeatures] Rotation lock toggled: %@", sender.selected ? @"ON" : @"OFF");
}

- (void)handleBackgroundTap:(UITapGestureRecognizer *)gesture {
    CGPoint location = [gesture locationInView:self];
    if (!CGRectContainsPoint(_panelView.frame, location)) {
        [self hide];
    }
}

- (void)handlePanGesture:(UIPanGestureRecognizer *)gesture {
    if (gesture.state == UIGestureRecognizerStateEnded) {
        CGPoint velocity = [gesture velocityInView:self];
        if (velocity.y > 500) { // Swipe down fast
            [self hide];
        }
    }
}

- (void)show {
    if (_isVisible) return;
    _isVisible = YES;
    
    UIWindow *keyWindow = [[UIApplication sharedApplication] keyWindow];
    if (!keyWindow) return;
    
    [keyWindow addSubview:self];
    
    // Animate in
    [UIView animateWithDuration:0.3 delay:0 options:UIViewAnimationOptionCurveEaseOut animations:^{
        _backgroundView.alpha = 1.0;
        _panelView.frame = CGRectMake(0, self.bounds.size.height - _panelView.bounds.size.height, _panelView.bounds.size.width, _panelView.bounds.size.height);
    } completion:nil];
    
    // Update battery info when shown
    [self updateBatteryInfo];
}

- (void)hide {
    if (!_isVisible) return;
    _isVisible = NO;
    
    [UIView animateWithDuration:0.25 delay:0 options:UIViewAnimationOptionCurveEaseIn animations:^{
        _backgroundView.alpha = 0.0;
        _panelView.frame = CGRectMake(0, self.bounds.size.height, _panelView.bounds.size.width, _panelView.bounds.size.height);
    } completion:^(BOOL finished) {
        [self removeFromSuperview];
    }];
}

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gestureRecognizer shouldReceiveTouch:(UITouch *)touch {
    // Allow tap on background to dismiss
    if (gestureRecognizer == _dismissGesture) {
        return YES;
    }
    return ![touch.view isDescendantOfView:_panelView];
}

// Handle low power mode changes from Battery module
- (void)lowPowerModeChanged:(NSNotification *)notification {
    [self updateBatteryInfo];
}

@end

// Swipe gesture handling variables
static UIView *_ccOverlayView = nil;
static BOOL _gestureRecognizerAdded = NO;

static void addControlCenterGestureRecognizer() {
    if (_gestureRecognizerAdded) return;
    
    UIWindow *keyWindow = [[UIApplication sharedApplication] keyWindow];
    if (!keyWindow) return;
    
    // Create overlay view to catch swipe up from bottom
    _ccOverlayView = [[UIView alloc] initWithFrame:keyWindow.bounds];
    _ccOverlayView.backgroundColor = [UIColor clearColor];
    _ccOverlayView.userInteractionEnabled = YES;
    _ccOverlayView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [keyWindow addSubview:_ccOverlayView];
    [_ccOverlayView release];
    
    _gestureRecognizerAdded = YES;
    NSLog(@"[IOS6ModernFeatures] ControlCenter gesture overlay added");
}

static void removeControlCenterGestureRecognizer() {
    if (!_gestureRecognizerAdded || !_ccOverlayView) return;
    
    [_ccOverlayView removeFromSuperview];
    _ccOverlayView = nil;
    _gestureRecognizerAdded = NO;
    NSLog(@"[IOS6ModernFeatures] ControlCenter gesture overlay removed");
}

// Notification observer for showing Control Center
static void setupShowObserver() {
    [[NSNotificationCenter defaultCenter] addObserverForName:@"IOS6ModernFeaturesShowControlCenter" object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *note) {
        Class moduleManagerClass = NSClassFromString(@"ModuleManager");
        if (moduleManagerClass) {
            id manager = [moduleManagerClass sharedInstance];
            id ccModule = [manager moduleForIdentifier:@"controlcenter"];
            if (ccModule && [ccModule respondsToSelector:@selector(showControlCenter)]) {
                [(ControlCenterModule *)ccModule showControlCenter];
            }
        }
    }];
}

@implementation ControlCenterModule {
    CCControlCenterView *_controlCenterView;
    BOOL _gestureHooked;
}

- (instancetype)init {
    self = [super initWithIdentifier:@"controlcenter" displayName:NSLocalizedString(@"Control Center", @"Control Center module")];
    if (self) {
        NSDictionary *prefs = [NSDictionary dictionaryWithContentsOfFile:kPrefsPath];
        if (!prefs || prefs[@"ModuleEnabled_controlcenter"] == nil) {
            [self setEnabled:YES];
        }
        _controlCenterView = nil;
        _gestureHooked = NO;
    }
    return self;
}

- (BOOL)isSupportedOnDevice {
    return YES; // All iOS 6 devices support swipe gestures
}

- (void)activate {
    NSLog(@"[IOS6ModernFeatures] ControlCenterModule ACTIVATED");
    
    // Create control center view
    ModuleManager *manager = [ModuleManager sharedInstance];
    id flashlightModule = [manager moduleForIdentifier:@"flashlight"];
    id bluetoothModule = [manager moduleForIdentifier:@"bluetooth"];
    id wifiModule = [manager moduleForIdentifier:@"wifi"];
    id batteryModule = [manager moduleForIdentifier:@"battery"];
    
    UIWindow *keyWindow = [[UIApplication sharedApplication] keyWindow];
    if (keyWindow) {
        _controlCenterView = [[CCControlCenterView alloc] initWithFrame:keyWindow.bounds
                                                         flashlightModule:flashlightModule
                                                         bluetoothModule:bluetoothModule
                                                             wifiModule:wifiModule
                                                         batteryModule:batteryModule];
        [_controlCenterView retain]; // Retain since we don't add as subview until show
    }
    
    // Add gesture overlay
    addControlCenterGestureRecognizer();
    _gestureHooked = YES;
    
    // Setup notification observer
    setupShowObserver();
}

- (void)deactivate {
    NSLog(@"[IOS6ModernFeatures] ControlCenterModule DEACTIVATED");
    
    if (_controlCenterView) {
        [_controlCenterView hide];
        [_controlCenterView release];
        _controlCenterView = nil;
    }
    
    if (_gestureHooked) {
        removeControlCenterGestureRecognizer();
        _gestureHooked = NO;
    }
    
    [[NSNotificationCenter defaultCenter] removeObserver:self name:@"IOS6ModernFeaturesShowControlCenter" object:nil];
}

- (void)showControlCenter {
    if (_controlCenterView) {
        [_controlCenterView show];
    }
}

@end