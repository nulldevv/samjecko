#import "TVMainViewController.h"
#import "TVClient.h"
#import "TVIcons.h"
#import <QuartzCore/QuartzCore.h>

@interface TVMainViewController () {
    UISegmentedControl *_modeSeg;
    TVPadView *_padView;
    TVTouchpadView *_touchpadView;
    UILabel *_statusLabel;
    UIView *_mediaControlsView;
}
@end

@implementation TVMainViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"TVRemote";
    self.view.backgroundColor = [UIColor colorWithRed:0.12 green:0.13 blue:0.15 alpha:1.0];
    
    UIBarButtonItem *settingsBtn = [[UIBarButtonItem alloc] initWithTitle:TVLocalizedString(@"SETTINGS")
                                                                    style:UIBarButtonItemStyleBordered
                                                                   target:self
                                                                   action:@selector(settingsTapped)];
    self.navigationItem.rightBarButtonItem = settingsBtn;
    
    UIBarButtonItem *kbBtn = [[UIBarButtonItem alloc] initWithTitle:TVLocalizedString(@"KEYBOARD")
                                                              style:UIBarButtonItemStyleBordered
                                                             target:self
                                                             action:@selector(keyboardTapped)];
    self.navigationItem.leftBarButtonItem = kbBtn;
    
    [self setupUI];
    [self updateStatusLabel];
    [[TVClient sharedClient] startDiscovery];
}

- (void)setupUI {
    CGFloat w = self.view.bounds.size.width;
    CGFloat h = self.view.bounds.size.height;
    
    // Status Bar / Target Header
    _statusLabel = [[UILabel alloc] initWithFrame:CGRectMake(16, 6, w - 32, 18)];
    _statusLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    _statusLabel.backgroundColor = [UIColor clearColor];
    _statusLabel.textColor = [UIColor colorWithWhite:0.75 alpha:1.0];
    _statusLabel.font = [UIFont boldSystemFontOfSize:12.0];
    _statusLabel.textAlignment = (NSTextAlignment)1;
    [self.view addSubview:_statusLabel];
    
    // Mode Segmented Control (Remote D-Pad vs Touchpad)
    NSArray *items = @[TVLocalizedString(@"BUTTONS_MODE"), TVLocalizedString(@"TOUCHPAD_MODE")];
    _modeSeg = [[UISegmentedControl alloc] initWithItems:items];
    _modeSeg.frame = CGRectMake((w - 200) / 2.0, 28, 200, 28);
    _modeSeg.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin;
    _modeSeg.segmentedControlStyle = UISegmentedControlStyleBar;
    _modeSeg.tintColor = [UIColor colorWithRed:0.28 green:0.30 blue:0.34 alpha:1.0];
    _modeSeg.selectedSegmentIndex = 0;
    [_modeSeg addTarget:self action:@selector(modeChanged:) forControlEvents:UIControlEventValueChanged];
    [self.view addSubview:_modeSeg];
    
    // System Buttons (Power, Back, Home, Menu) with crisp CoreGraphics vector icons
    CGFloat topBtnY = 62;
    CGFloat topBtnW = (w - 50) / 4.0;
    CGFloat topBtnH = 38.0;
    
    UIColor *white = [UIColor whiteColor];
    CGSize iconSz = CGSizeMake(18, 18);
    NSArray *sysKeys = @[
        @{@"t": @"", @"img": [TVIcons powerIcon:CGSizeMake(20, 20) color:white], @"k": @(TVKeyCodePower), @"c": [UIColor colorWithRed:0.7 green:0.2 blue:0.2 alpha:1.0]},
        @{@"t": TVLocalizedString(@"BTN_BACK"), @"img": [TVIcons backIcon:iconSz color:white], @"k": @(TVKeyCodeBack), @"c": [UIColor colorWithRed:0.22 green:0.23 blue:0.26 alpha:1.0]},
        @{@"t": TVLocalizedString(@"BTN_HOME"), @"img": [TVIcons homeIcon:iconSz color:white], @"k": @(TVKeyCodeHome), @"c": [UIColor colorWithRed:0.22 green:0.23 blue:0.26 alpha:1.0]},
        @{@"t": TVLocalizedString(@"BTN_MENU"), @"img": [TVIcons menuIcon:iconSz color:white], @"k": @(TVKeyCodeMenu), @"c": [UIColor colorWithRed:0.22 green:0.23 blue:0.26 alpha:1.0]}
    ];
    
    for (int i = 0; i < 4; i++) {
        CGFloat bx = 16 + i * (topBtnW + 6);
        UIButton *btn = [UIButton buttonWithType:UIButtonTypeCustom];
        btn.frame = CGRectMake(bx, topBtnY, topBtnW, topBtnH);
        btn.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        [btn setImage:sysKeys[i][@"img"] forState:UIControlStateNormal];
        [btn setTitle:sysKeys[i][@"t"] forState:UIControlStateNormal];
        [btn setTitleColor:white forState:UIControlStateNormal];
        btn.titleLabel.font = [UIFont boldSystemFontOfSize:12.0];
        btn.tag = [sysKeys[i][@"k"] integerValue];
        btn.backgroundColor = sysKeys[i][@"c"];
        btn.layer.cornerRadius = 6.0;
        btn.layer.borderColor = [UIColor colorWithWhite:0.35 alpha:1.0].CGColor;
        btn.layer.borderWidth = 1.0;
        [btn addTarget:self action:@selector(systemButtonTapped:) forControlEvents:UIControlEventTouchUpInside];
        [self.view addSubview:btn];
    }
    
    // Center interactive area: D-Pad or Touchpad
    CGFloat padY = 106;
    CGFloat padSize = (h <= 420) ? 190 : 220;
    _padView = [[TVPadView alloc] initWithFrame:CGRectMake((w - padSize) / 2.0, padY, padSize, padSize)];
    _padView.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin;
    _padView.delegate = self;
    [self.view addSubview:_padView];
    
    _touchpadView = [[TVTouchpadView alloc] initWithFrame:CGRectMake(20, padY + 6, w - 40, padSize - 12)];
    _touchpadView.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    _touchpadView.delegate = self;
    _touchpadView.hidden = YES;
    [self.view addSubview:_touchpadView];
    
    // Bottom Media & Volume Controls
    CGFloat botY = padY + padSize + 8;
    if (h > 480) botY += 20;
    
    _mediaControlsView = [[UIView alloc] initWithFrame:CGRectMake(16, botY, w - 32, 78)];
    _mediaControlsView.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    [self.view addSubview:_mediaControlsView];
    
    CGFloat mw = _mediaControlsView.bounds.size.width;
    CGFloat vBtnW = (mw - 16) / 3.0;
    
    UIButton *vDown = [self makeMediaButtonWithTitle:@" VOL-" image:[TVIcons volumeDownIcon:iconSz color:white] frame:CGRectMake(0, 0, vBtnW, 36) key:TVKeyCodeVolumeDown];
    [_mediaControlsView addSubview:vDown];
    
    UIButton *vMute = [self makeMediaButtonWithTitle:@" MUTE" image:[TVIcons volumeMuteIcon:iconSz color:white] frame:CGRectMake(vBtnW + 8, 0, vBtnW, 36) key:TVKeyCodeMute];
    [_mediaControlsView addSubview:vMute];
    
    UIButton *vUp = [self makeMediaButtonWithTitle:@" VOL+" image:[TVIcons volumeUpIcon:iconSz color:white] frame:CGRectMake(2 * (vBtnW + 8), 0, vBtnW, 36) key:TVKeyCodeVolumeUp];
    [_mediaControlsView addSubview:vUp];
    
    // Row 2: Media Rewind, Play/Pause, Fast-Forward (vector icons)
    CGSize mediaSz = CGSizeMake(24, 24);
    UIButton *mRew = [self makeMediaButtonWithTitle:nil image:[TVIcons rewindIcon:mediaSz color:white] frame:CGRectMake(0, 42, vBtnW, 36) key:TVKeyCodeRewind];
    [_mediaControlsView addSubview:mRew];
    
    UIButton *mPlay = [self makeMediaButtonWithTitle:nil image:[TVIcons playPauseIcon:mediaSz color:white] frame:CGRectMake(vBtnW + 8, 42, vBtnW, 36) key:TVKeyCodePlayPause];
    mPlay.backgroundColor = [UIColor colorWithRed:0.2 green:0.4 blue:0.6 alpha:1.0];
    [_mediaControlsView addSubview:mPlay];
    
    UIButton *mFF = [self makeMediaButtonWithTitle:nil image:[TVIcons fastForwardIcon:mediaSz color:white] frame:CGRectMake(2 * (vBtnW + 8), 42, vBtnW, 36) key:TVKeyCodeFastForward];
    [_mediaControlsView addSubview:mFF];
}

- (UIButton *)makeMediaButtonWithTitle:(NSString *)title image:(UIImage *)img frame:(CGRect)frame key:(TVKeyCode)key {
    UIButton *btn = [UIButton buttonWithType:UIButtonTypeCustom];
    btn.frame = frame;
    if (img) [btn setImage:img forState:UIControlStateNormal];
    if (title) {
        [btn setTitle:title forState:UIControlStateNormal];
        [btn setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    }
    btn.titleLabel.font = [UIFont boldSystemFontOfSize:13.0];
    btn.tag = key;
    btn.backgroundColor = [UIColor colorWithRed:0.20 green:0.21 blue:0.24 alpha:1.0];
    btn.layer.cornerRadius = 6.0;
    btn.layer.borderColor = [UIColor colorWithWhite:0.35 alpha:1.0].CGColor;
    btn.layer.borderWidth = 1.0;
    [btn addTarget:self action:@selector(systemButtonTapped:) forControlEvents:UIControlEventTouchUpInside];
    return btn;
}

- (void)updateStatusLabel {
    TVClient *client = [TVClient sharedClient];
    _statusLabel.text = [NSString stringWithFormat:@"TV: %@:%ld (%@)", client.host, (long)client.port, client.protocol];
}

- (void)modeChanged:(UISegmentedControl *)seg {
    if (seg.selectedSegmentIndex == 0) {
        _padView.hidden = NO;
        _touchpadView.hidden = YES;
    } else {
        _padView.hidden = YES;
        _touchpadView.hidden = NO;
    }
}

- (void)systemButtonTapped:(UIButton *)sender {
    [[TVClient sharedClient] sendKeyCode:(TVKeyCode)sender.tag];
}

- (void)keyboardTapped {
    UIAlertView *alert = [[UIAlertView alloc] initWithTitle:TVLocalizedString(@"KEYBOARD")
                                                    message:TVLocalizedString(@"TYPE_TEXT_PLACEHOLDER")
                                                   delegate:self
                                          cancelButtonTitle:TVLocalizedString(@"CANCEL")
                                          otherButtonTitles:TVLocalizedString(@"SEND"), nil];
    alert.alertViewStyle = UIAlertViewStylePlainTextInput;
    [alert show];
}

- (void)alertView:(UIAlertView *)alertView clickedButtonAtIndex:(NSInteger)buttonIndex {
    if (buttonIndex == 1) {
        UITextField *field = [alertView textFieldAtIndex:0];
        if (field.text.length > 0) {
            [[TVClient sharedClient] sendText:field.text];
        }
    }
}

- (void)settingsTapped {
    TVSettingsViewController *svc = [[TVSettingsViewController alloc] init];
    svc.delegate = self;
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:svc];
    nav.navigationBar.tintColor = [UIColor colorWithRed:0.18 green:0.20 blue:0.23 alpha:1.0];
    [self presentViewController:nav animated:YES completion:nil];
}

#pragma mark - TVPadDelegate

- (void)tvPadDidPressKey:(TVKeyCode)key {
    [[TVClient sharedClient] sendKeyCode:key];
}

#pragma mark - TVTouchpadDelegate

- (void)touchpadDidTap {
    [[TVClient sharedClient] sendMouseClick];
}

- (void)touchpadDidPanDeltaX:(CGFloat)dx deltaY:(CGFloat)dy {
    [[TVClient sharedClient] sendMouseMoveX:(int)dx y:(int)dy];
}

#pragma mark - TVSettingsDelegate

- (void)tvSettingsDidUpdate {
    NSUserDefaults *defs = [NSUserDefaults standardUserDefaults];
    TVClient *c = [TVClient sharedClient];
    c.host = [defs stringForKey:TV_PREF_HOST] ?: TV_DEFAULT_HOST;
    c.port = [defs integerForKey:TV_PREF_PORT] ?: TV_DEFAULT_PORT;
    c.protocol = [defs stringForKey:TV_PREF_PROTO] ?: TV_DEFAULT_PROTO;
    [self updateStatusLabel];
}

@end
