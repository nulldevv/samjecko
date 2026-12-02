#import "GFStreamViewController.h"
#import "GFGamepadOverlayView.h"
#import "GFSignaling.h"
#import "GFPeer.h"
#import "GFSDP.h"
#import "GFCloudMatch.h"
#import "GFVideoDecoder.h"
#import "GFVideoView.h"
#import "GFAudioPlayer.h"
#import "GFSettings.h"
#import "GFTheme.h"
#import "GFUtils.h"
#import "GFModern.h"
#import "GFCommon.h"

// A view that takes keyboard input and forwards it as key presses

static UIImage *AuditDirectionIcon(NSString *direction, UIColor *color)
{
    if (![@[@"left", @"right", @"up", @"down"] containsObject:direction]) return nil;
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(18, 18), NO, 0);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    CGContextTranslateCTM(ctx, 9, 9);
    CGFloat angle = [direction isEqualToString:@"left"] ? 3.14159265 :
        ([direction isEqualToString:@"up"] ? -1.57079633 : ([direction isEqualToString:@"down"] ? 1.57079633 : 0));
    CGContextRotateCTM(ctx, angle);
    CGContextSetStrokeColorWithColor(ctx, color.CGColor);
    CGContextSetLineWidth(ctx, 2);
    CGContextSetLineCap(ctx, kCGLineCapRound);
    CGContextSetLineJoin(ctx, kCGLineJoinRound);
    CGContextMoveToPoint(ctx, -6, 0);
    CGContextAddLineToPoint(ctx, 6, 0);
    CGContextMoveToPoint(ctx, 1, -5);
    CGContextAddLineToPoint(ctx, 6, 0);
    CGContextAddLineToPoint(ctx, 1, 5);
    CGContextStrokePath(ctx);
    UIImage *image = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return image;
}

@interface GFKeyInputView : UIView <UIKeyInput>
@property (nonatomic, copy) void (^onCharacter)(unichar c);
@property (nonatomic, copy) void (^onBackspace)(void);
@property (nonatomic, strong) UIView *accessory;
@end

@implementation GFKeyInputView
- (BOOL)canBecomeFirstResponder { return YES; }
- (BOOL)hasText { return YES; }
- (UIView *)inputAccessoryView { return self.accessory; }
- (UIKeyboardType)keyboardType { return UIKeyboardTypeASCIICapable; }
- (UITextAutocorrectionType)autocorrectionType { return UITextAutocorrectionTypeNo; }
- (UITextAutocapitalizationType)autocapitalizationType { return UITextAutocapitalizationTypeNone; }
- (UIKeyboardAppearance)keyboardAppearance { return UIKeyboardAppearanceAlert; }
- (void)insertText:(NSString *)text
{
    for (NSUInteger i = 0; i < text.length; i++) if (self.onCharacter) self.onCharacter([text characterAtIndex:i]);
}
- (void)deleteBackward
{
    if (self.onBackspace) self.onBackspace();
}
@end

@interface GFStreamViewController () <GFSignalingDelegate, GFPeerDelegate, UIActionSheetDelegate, UIGestureRecognizerDelegate>
@property (nonatomic, strong) GFSession *session;
@property (nonatomic, copy) NSString *gameTitle;
@property (nonatomic, strong) GFSignaling *signaling;
@property (nonatomic, strong) GFPeer *peer;
@property (nonatomic, strong) GFVideoDecoder *decoder;
@property (nonatomic, strong) GFAudioPlayer *audio;
@property (nonatomic, strong) GFVideoView *videoView;
@property (nonatomic, strong) GFGamepadOverlayView *gamepad;
@property (nonatomic, strong) UILabel *statusLabel;
@property (nonatomic, strong) UILabel *statsLabel;
@property (nonatomic, strong) UILabel *toastLabel;
@property (nonatomic, strong) UIButton *menuButton;
@property (nonatomic, strong) UIButton *keyboardButton;
@property (nonatomic, strong) UIButton *inputModeButton;
@property (nonatomic) BOOL keyboardAfterMenu;
@property (nonatomic, strong) UIActionSheet *streamMenu;
@property (nonatomic) BOOL heldMouseButton;
@property (nonatomic, strong) GFKeyInputView *keyInput;
@property (nonatomic, strong) UIActivityIndicatorView *spinner;
@property (nonatomic) BOOL mouseMode;
@property (nonatomic) BOOL inputPreview;
@property (nonatomic) BOOL finished;
@property (nonatomic) BOOL gotFirstFrame;
@property (nonatomic) BOOL offerHandled;
@property (nonatomic, strong) NSDate *startedAt;
@property (nonatomic) CGPoint lastPan;
@property (nonatomic) CGFloat mouseRemainderX, mouseRemainderY;
@property (nonatomic, strong) NSDictionary *lastStats;
@property (nonatomic) uint64_t lastDecoderErrors;
@end

@implementation GFStreamViewController

- (instancetype)initWithSession:(GFSession *)session title:(NSString *)title
{
    if ((self = [super initWithNibName:nil bundle:nil])) {
        _session = session;
        _mouseMode = YES;
        _gameTitle = [title copy];
        self.modalPresentationStyle = UIModalPresentationFullScreen;
        self.modalTransitionStyle = UIModalTransitionStyleCrossDissolve;
        self.wantsFullScreenLayout = YES;
    }
    return self;
}

- (void)dealloc
{
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

#pragma mark - View

- (void)viewDidLoad
{
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor blackColor];
    self.videoView = [[GFVideoView alloc] initWithFrame:self.view.bounds];
    self.videoView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [self.view addSubview:self.videoView];

    // mouse surface: pan = move, tap = left click, two-finger tap = right click, two-finger pan = wheel
    UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(mousePan:)];
    pan.maximumNumberOfTouches = 1;
    pan.delegate = self;
    [self.videoView addGestureRecognizer:pan];
    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(mouseTap:)];
    tap.delegate = self;
    [tap requireGestureRecognizerToFail:pan];
    [self.videoView addGestureRecognizer:tap];
    UITapGestureRecognizer *twoTap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(mouseRightTap:)];
    twoTap.numberOfTouchesRequired = 2;
    twoTap.delegate = self;
    [self.videoView addGestureRecognizer:twoTap];
    [tap requireGestureRecognizerToFail:twoTap];
    UIPanGestureRecognizer *wheel = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(mouseWheel:)];
    wheel.minimumNumberOfTouches = 2;
    wheel.maximumNumberOfTouches = 2;
    wheel.delegate = self;
    [self.videoView addGestureRecognizer:wheel];
    UILongPressGestureRecognizer *hold = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(mouseHold:)];
    hold.minimumPressDuration = 0.5;
    hold.delegate = self;
    [self.videoView addGestureRecognizer:hold];

    self.gamepad = [[GFGamepadOverlayView alloc] initWithFrame:self.view.bounds];
    self.gamepad.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.gamepad.controlOpacity = [GFSettings gamepadOpacity];
    self.gamepad.hidden = self.mouseMode || ![GFSettings touchGamepad];
    self.keyboardButton.hidden = self.inputModeButton.hidden = [GFSettings hideInputButtons];
    __weak GFStreamViewController *weakSelf = self;
    self.gamepad.onChange = ^(GFGamepadState state) { [weakSelf.peer sendGamepad:state]; };
    [self.view addSubview:self.gamepad];

    self.statusLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    self.statusLabel.font = [UIFont systemFontOfSize:GFIsPad() ? 16 : 13];
    self.statusLabel.textColor = [UIColor whiteColor];
    self.statusLabel.backgroundColor = [UIColor colorWithWhite:0 alpha:0.5];
    self.statusLabel.textAlignment = UITextAlignmentCenter;
    self.statusLabel.numberOfLines = 0;
    self.statusLabel.text = L(@"Connecting…");
    [self.view addSubview:self.statusLabel];

    self.spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleWhiteLarge];
    [self.spinner startAnimating];
    [self.view addSubview:self.spinner];

    self.statsLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    self.statsLabel.font = [UIFont fontWithName:@"Courier-Bold" size:11];
    self.statsLabel.textColor = [UIColor colorWithRed:0.6 green:1 blue:0.3 alpha:1];
    self.statsLabel.backgroundColor = [UIColor colorWithWhite:0 alpha:0.45];
    self.statsLabel.numberOfLines = 0;
    self.statsLabel.hidden = ![GFSettings showStats];
    [self.view addSubview:self.statsLabel];

    self.toastLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    self.toastLabel.font = [UIFont boldSystemFontOfSize:GFIsPad() ? 16 : 13];
    self.toastLabel.textColor = [UIColor whiteColor];
    self.toastLabel.backgroundColor = [UIColor colorWithRed:0.3 green:0.5 blue:0.05 alpha:0.85];
    self.toastLabel.textAlignment = UITextAlignmentCenter;
    self.toastLabel.numberOfLines = 0;
    self.toastLabel.hidden = YES;
    [self.view addSubview:self.toastLabel];

    self.menuButton = [UIButton buttonWithType:UIButtonTypeCustom];
    [self.menuButton setImage:[[GFTheme shared] gearIconWhite] forState:UIControlStateNormal];
    self.menuButton.backgroundColor = [UIColor colorWithWhite:0 alpha:0.35];
    self.menuButton.layer.cornerRadius = 16;
    self.menuButton.alpha = 0.7;
    self.menuButton.accessibilityLabel = L(@"Stream menu");
    [self.menuButton addTarget:self action:@selector(showMenu) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:self.menuButton];
    self.keyboardButton = [self inputButton:L(@"Keyboard") action:@selector(showKeyboard)];
    self.inputModeButton = [self inputButton:L(@"Touchpad") action:@selector(toggleInputMode)];
    [self updateInputMode];

    self.keyInput = [[GFKeyInputView alloc] initWithFrame:CGRectMake(0, 0, 1, 1)];
    self.keyInput.onCharacter = ^(unichar c) { [weakSelf typeCharacter:c]; };
    self.keyInput.onBackspace = ^{ [weakSelf tapKey:[GFInputProtocol keyNamed:@"backspace"]]; };
    self.keyInput.accessory = [self keyboardAccessory];
    [self.view addSubview:self.keyInput];

    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(settingsChanged) name:GFSettingsDidChangeNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(appWillResign) name:UIApplicationWillResignActiveNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(appDidBecomeActive) name:UIApplicationDidBecomeActiveNotification object:nil];
}

- (UIButton *)inputButton:(NSString *)title action:(SEL)action
{
    UIButton *button = [UIButton buttonWithType:UIButtonTypeCustom];
    button.titleLabel.font = [UIFont boldSystemFontOfSize:13];
    [button setTitle:title forState:UIControlStateNormal];
    [button setTitleColor:[[GFTheme shared] primaryTextColor] forState:UIControlStateNormal];
    [button setBackgroundImage:[[GFTheme shared] buttonImageHighlighted:NO] forState:UIControlStateNormal];
    [button setBackgroundImage:[[GFTheme shared] buttonImageHighlighted:YES] forState:UIControlStateHighlighted];
    [button addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:button];return button;
}

- (void)releasePointer
{
    if(self.heldMouseButton) [self.peer sendMouseButton:1 pressed:NO];
    self.heldMouseButton = NO;self.mouseRemainderX = self.mouseRemainderY = 0;
}

- (void)updateInputMode
{
    [self releasePointer];[self.gamepad releaseAllControls];
    self.gamepad.hidden = self.mouseMode || ![GFSettings touchGamepad];
    self.keyboardButton.hidden = self.inputModeButton.hidden = [GFSettings hideInputButtons];
    [self.inputModeButton setTitle:self.mouseMode ? L(@"Touchpad") : L(@"Gamepad") forState:UIControlStateNormal];
    self.inputModeButton.accessibilityLabel = self.mouseMode ? L(@"Mouse mode: on") : L(@"Mouse mode: off");
}

- (void)toggleInputMode
{
    self.mouseMode = !self.mouseMode;
    if(!self.mouseMode && ![GFSettings touchGamepad]) [GFSettings setTouchGamepad:YES];
    [self updateInputMode];
    [self showToast:self.mouseMode ? L(@"Mouse mode: drag to move, tap to click, two fingers for the right button") : L(@"Mouse mode off")];
}

- (void)showKeyboard
{
    if(self.finished)return;
    if([self.keyInput isFirstResponder]) { [self hideKeyboard];return; }
    self.mouseMode = YES;[self updateInputMode];
    [self.keyInput becomeFirstResponder];
}

- (UIView *)keyboardAccessory
{
    UIToolbar *bar = [[UIToolbar alloc] initWithFrame:CGRectMake(0, 0, self.view.bounds.size.width, 44)];
    bar.barStyle = UIBarStyleBlack;
    NSMutableArray *items = [NSMutableArray array];
    NSArray *keys = @[ @[ @"Esc", @"escape" ], @[ @"Tab", @"tab" ], @[ @"Enter", @"enter" ], @[ @"", @"up" ], @[ @"", @"down" ], @[ @"", @"left" ], @[ @"", @"right" ], @[ @"F1", @"f1" ], @[ @"F5", @"f5" ] ];
    for (NSArray *k in keys) {
        UIImage *arrow = AuditDirectionIcon([k objectAtIndex:1], [UIColor whiteColor]);
        UIBarButtonItem *item = arrow ? [[UIBarButtonItem alloc] initWithImage:arrow style:UIBarButtonItemStyleBordered target:self action:@selector(accessoryKey:)] : [[UIBarButtonItem alloc] initWithTitle:[k objectAtIndex:0] style:UIBarButtonItemStyleBordered target:self action:@selector(accessoryKey:)];
        item.accessibilityLabel = [k objectAtIndex:1];
        [items addObject:item];
    }
    [items addObject:[[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemFlexibleSpace target:nil action:nil]];
    [items addObject:[[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemDone target:self action:@selector(hideKeyboard)]];
    bar.items = items;
    return bar;
}

- (void)viewDidLayoutSubviews
{
    [super viewDidLayoutSubviews];
    CGFloat w = self.view.bounds.size.width, h = self.view.bounds.size.height;
    UIEdgeInsets safe = GFSafeAreaInsets(self.view);   // the notch (iOS 11+), else zero
    UIEdgeInsets controlsSafe = safe;controlsSafe.top += 44;
    self.gamepad.safeInsets = controlsSafe;
    self.spinner.center = CGPointMake(w / 2, h / 2);
    CGSize s = [self.statusLabel.text sizeWithFont:self.statusLabel.font constrainedToSize:CGSizeMake(w - 80, 120)];
    self.statusLabel.frame = CGRectMake((w - s.width - 24) / 2, h / 2 + 40, s.width + 24, s.height + 12);
    self.menuButton.frame = CGRectMake(safe.left + 8, safe.top + 6, 32, 32);
    self.keyboardButton.frame = CGRectMake(safe.left + 48, safe.top + 6, 92, 32);
    self.inputModeButton.frame = CGRectMake(safe.left + 146, safe.top + 6, 92, 32);
    CGSize st = [self.statsLabel.text sizeWithFont:self.statsLabel.font constrainedToSize:CGSizeMake(w / 2 - safe.right - 40, 200)];
    self.statsLabel.frame = CGRectMake(w / 2 + 30, safe.top + 6, st.width + 10, st.height + 6);
    CGSize ts = [self.toastLabel.text sizeWithFont:self.toastLabel.font constrainedToSize:CGSizeMake(w - 80, 100)];
    self.toastLabel.frame = CGRectMake((w - ts.width - 30) / 2, safe.top + 50, ts.width + 30, ts.height + 14);
}

#if __IPHONE_OS_VERSION_MAX_ALLOWED >= 110000
// iOS 11 and newer: a swipe from an edge is the game's first (a second one goes to the system), and the home
// indicator fades away over the picture
- (UIRectEdge)preferredScreenEdgesDeferringSystemGestures { return UIRectEdgeAll; }
- (BOOL)prefersHomeIndicatorAutoHidden { return YES; }
#endif

- (void)viewWillAppear:(BOOL)animated
{
    [super viewWillAppear:animated];
    // iOS 6 only listens to the application for the status bar (iOS 7+ ask prefersStatusBarHidden)
    [[UIApplication sharedApplication] setStatusBarHidden:YES withAnimation:UIStatusBarAnimationFade];
    GFModernStatusBarChanged(self);
}

- (void)viewWillDisappear:(BOOL)animated
{
    [super viewWillDisappear:animated];
    [[UIApplication sharedApplication] setStatusBarHidden:NO withAnimation:UIStatusBarAnimationFade];
}

- (void)viewDidAppear:(BOOL)animated
{
    [super viewDidAppear:animated];
    if (self.startedAt) return;
    self.startedAt = [NSDate date];
    [UIApplication sharedApplication].idleTimerDisabled = YES;
    if(!self.inputPreview) [self startPipeline];
    else { [self.spinner stopAnimating];self.statusLabel.hidden = YES; }
}

- (BOOL)shouldAutorotate { return YES; }
- (NSUInteger)supportedInterfaceOrientations { return UIInterfaceOrientationMaskLandscape; }
- (UIInterfaceOrientation)preferredInterfaceOrientationForPresentation { return UIInterfaceOrientationLandscapeRight; }
- (BOOL)prefersStatusBarHidden { return YES; }

- (void)settingsChanged
{
    self.gamepad.controlOpacity = [GFSettings gamepadOpacity];
    self.gamepad.hidden = self.mouseMode || ![GFSettings touchGamepad];
    self.keyboardButton.hidden = self.inputModeButton.hidden = [GFSettings hideInputButtons];
    self.statsLabel.hidden = ![GFSettings showStats];
}

- (void)appWillResign
{
    [self releasePointer];[self.gamepad releaseAllControls];
    [self hideKeyboard];
    // the host keeps running; release every button so nothing stays pressed
    GFGamepadState zero;
    memset(&zero, 0, sizeof(zero));
    [self.peer sendGamepad:zero];
}

- (void)appDidBecomeActive
{
    [self.peer requestKeyframe];
}

#pragma mark - Pipeline

- (void)startPipeline
{
    if (![GFVideoDecoder isAvailable]) {
        [self endWithMessage:L(@"This device has no usable hardware video decoder (VideoToolbox).")];
        return;
    }
    self.decoder = [[GFVideoDecoder alloc] init];
    GFVideoDecoder *decoder = self.decoder;
    self.videoView.frameSource = ^CVPixelBufferRef { return [decoder copyLatestFrame]; };
    [self.videoView startDisplayLink];
    self.audio = [[GFAudioPlayer alloc] init];
    [self.audio start];
    self.statusLabel.text = L(@"Contacting the game server…");
    [self.view setNeedsLayout];
    self.signaling = [[GFSignaling alloc] initWithSession:self.session delegate:self];
    [self.signaling connect];
}

- (void)signalingDidConnect:(GFSignaling *)signaling
{
    self.statusLabel.text = L(@"Waiting for the server's offer…");
    [self.view setNeedsLayout];
}

- (void)signaling:(GFSignaling *)signaling didReceiveOffer:(NSString *)sdp
{
    if (self.offerHandled || self.finished) return;
    self.offerHandled = YES;
    GFSDPOffer *offer = [GFSDPOffer offerWithSDP:sdp serverIp:self.session.serverIp];
    if (offer.h264PayloadType < 0) {
        [self endWithMessage:L(@"The server offered no H.264 video stream.")];
        return;
    }
    GFLog(@"Offer: H264 pt %ld (%@), opus %ld, red %ld, sctp %ld, %lu candidates, fingerprint %@", (long)offer.h264PayloadType, offer.h264Fmtp,
          (long)offer.opusPayloadType, (long)offer.redPayloadType, (long)offer.sctpPort, (unsigned long)offer.candidates.count, offer.fingerprint);
    self.peer = [[GFPeer alloc] initWithSession:self.session offer:offer delegate:self];
    CGSize size = [GFSettings streamSize];
    self.peer.streamWidth = self.session.width ?: (NSInteger)size.width;
    self.peer.streamHeight = self.session.height ?: (NSInteger)size.height;
    self.peer.streamFps = self.session.fps ?: [GFSettings streamFps];
    self.peer.maxKbps = [GFSettings maxBitrateMbps] * 1000;
    GFVideoDecoder *decoder = self.decoder;
    GFAudioPlayer *audio = self.audio;
    NSInteger redPT = offer.redPayloadType;
    self.peer.videoSink = ^(const uint8_t *au, size_t len, uint32_t ts, BOOL keyframe, BOOL damaged) {
        [decoder decodeAccessUnit:au length:len timestamp:ts keyframe:keyframe];
    };
    self.peer.audioSink = ^(const uint8_t *payload, size_t len, uint16_t seq, uint8_t pt, uint32_t ts) {
        [audio pushPacket:payload length:len sequence:seq payloadType:pt redPayloadType:redPT];
    };
    [self.peer start];
}

- (void)signaling:(GFSignaling *)signaling didReceiveCandidate:(NSDictionary *)candidate
{
    [self.peer addRemoteCandidate:candidate];
}

- (void)signaling:(GFSignaling *)signaling didClose:(NSString *)reason
{
    if (self.finished) return;
    if ([reason isEqualToString:@"BYE"] || [reason isEqualToString:@"peerRemoved"]) {
        [self endWithMessage:L(@"The session was ended by the server.")];
    } else if (!self.peer.isConnected) {
        [self endWithMessage:[NSString stringWithFormat:L(@"Signaling failed: %@"), reason]];
    } else {
        GFLog(@"Signaling dropped after the stream was up (%@); carrying on", reason);
    }
}

#pragma mark - Peer

- (void)peer:(GFPeer *)peer status:(NSString *)status
{
    if (self.gotFirstFrame) return;
    self.statusLabel.text = status;
    [self.view setNeedsLayout];
}

- (void)peer:(GFPeer *)peer didCreateAnswer:(NSString *)sdp nvstSDP:(NSString *)nvstSDP
{
    [self.signaling sendAnswer:sdp nvstSDP:nvstSDP];
}

- (void)peer:(GFPeer *)peer didGatherCandidate:(NSDictionary *)candidate
{
    [self.signaling sendCandidate:candidate];
}

- (void)peerDidConnect:(GFPeer *)peer
{
    self.statusLabel.text = L(@"Connected, waiting for the first picture…");
    [self.view setNeedsLayout];
}

- (void)peer:(GFPeer *)peer inputReadyWithProtocolVersion:(NSInteger)version
{
    // A gesture may have begun while input negotiation was still pending.
    // Reset recognizers and apply the initial mode when the channel is usable.
    for (UIGestureRecognizer *gesture in self.videoView.gestureRecognizers) { gesture.enabled = NO; gesture.enabled = YES; }
    [self updateInputMode];
    [self showToast:L(@"Controls connected")];
}

- (void)peer:(GFPeer *)peer didReceiveControlMessage:(NSDictionary *)message
{
    NSString *type = GFStr([message objectForKey:@"type"]);
    if ([type isEqualToString:@"timerNotification"]) {
        NSInteger seconds = GFInt([message objectForKey:@"secondsLeft"]);
        if (seconds > 0) [self showToast:[NSString stringWithFormat:L(@"Session time left: %@"), [GFUtils formatDuration:seconds]]];
    } else {
        GFLog(@"Control message: %@", message);
    }
}

- (void)peer:(GFPeer *)peer stats:(NSDictionary *)stats
{
    self.lastStats = stats;
    // only a genuine decode error (broken reference chain) needs a fresh keyframe; a dropped input because the
    // queue was briefly full does not, and asking for one every time just makes a busy moment worse.
    uint64_t errors = self.decoder.errors;
    if (errors != self.lastDecoderErrors) {
        self.lastDecoderErrors = errors;
        if (self.gotFirstFrame) [peer requestKeyframe];
    }
    if (!self.gotFirstFrame && self.decoder.decodedFrames > 0) {
        self.gotFirstFrame = YES;
        [self.spinner stopAnimating];
        self.statusLabel.hidden = YES;
        GFLog(@"First picture after %.1f s", -[self.startedAt timeIntervalSinceNow]);
    }
    if (!self.statsLabel.hidden) {
        self.statsLabel.text = [NSString stringWithFormat:@"%.0f fps  %.0f kb/s  rtt %.0f ms\nlost %@  pli %@  nack %@\ndec %llu (%.1f ms) err %llu drop %llu\naudio %@ pk  buf %ld ms  conceal %llu",
                                [[stats objectForKey:@"fps"] doubleValue], [[stats objectForKey:@"kbps"] doubleValue], [[stats objectForKey:@"rtt"] doubleValue],
                                [stats objectForKey:@"lost"], [stats objectForKey:@"pli"], [stats objectForKey:@"nack"],
                                self.decoder.decodedFrames, self.decoder.averageDecodeMs, self.decoder.errors, self.decoder.droppedInputs,
                                [stats objectForKey:@"audio"], (long)self.audio.bufferedMs, self.audio.concealed];
        [self.view setNeedsLayout];
    }
}

- (void)peer:(GFPeer *)peer didDisconnect:(NSString *)reason
{
    [self endWithMessage:reason];
}

#pragma mark - Ending

- (void)endWithMessage:(NSString *)message
{
    if (self.finished) return;
    [self releasePointer];[self.gamepad releaseAllControls];
    self.finished = YES;
    GFLog(@"Stream over: %@", message ?: @"-");
    [self.keyInput resignFirstResponder];
    [self.videoView stopDisplayLink];
    [self.peer close];
    self.peer = nil;
    [self.signaling close];
    self.signaling = nil;
    [self.audio stop];
    [self.decoder invalidate];
    [UIApplication sharedApplication].idleTimerDisabled = NO;
    if(!self.inputPreview) [GFCloudMatch stopSession:self.session completion:nil];
    if (self.onFinished) self.onFinished(message);
}

#pragma mark - Menu

- (void)showMenu
{
    UIActionSheet *sheet = [[UIActionSheet alloc] initWithTitle:self.gameTitle delegate:self cancelButtonTitle:nil destructiveButtonTitle:nil otherButtonTitles:nil];
    self.streamMenu = sheet;
    [sheet addButtonWithTitle:L(@"Keyboard")];
    [sheet addButtonWithTitle:self.gamepad.hidden ? L(@"Show gamepad") : L(@"Hide gamepad")];
    [sheet addButtonWithTitle:self.mouseMode ? L(@"Mouse mode: on") : L(@"Mouse mode: off")];
    [sheet addButtonWithTitle:self.statsLabel.hidden ? L(@"Show statistics") : L(@"Hide statistics")];
    [sheet addButtonWithTitle:L(@"Send Escape")];
    [sheet addButtonWithTitle:L(@"Send Alt+Enter")];
    [sheet addButtonWithTitle:L(@"Quit game")];
    [sheet addButtonWithTitle:[GFSettings hideInputButtons] ? L(@"Show input buttons") : L(@"Hide input buttons")];
    sheet.cancelButtonIndex = [sheet addButtonWithTitle:L(@"Back to game")];
    if (GFIsPad()) [sheet showFromRect:self.menuButton.frame inView:self.view animated:YES];
    else [sheet showInView:self.view.window ?: self.view];
}

- (void)actionSheet:(UIActionSheet *)sheet clickedButtonAtIndex:(NSInteger)index
{
    if (index < 0 || index == sheet.cancelButtonIndex) return;
    switch (index) {
        case 0: self.keyboardAfterMenu = YES; break;
        case 1: { BOOL show = self.gamepad.hidden; self.mouseMode = !show; [GFSettings setTouchGamepad:show]; [self updateInputMode]; break; }
        case 2: [self toggleInputMode]; break;
        case 3: [GFSettings setShowStats:self.statsLabel.hidden]; break;
        case 4: [self tapKey:[GFInputProtocol keyNamed:@"escape"]]; break;
        case 5: {
            GFKeyStroke alt = [GFInputProtocol keyNamed:@"alt"], enter = [GFInputProtocol keyNamed:@"enter"];
            [self.peer sendKey:alt pressed:YES];
            enter.modifiers = 0x04;
            [self.peer sendKey:enter pressed:YES];
            [self.peer sendKey:enter pressed:NO];
            [self.peer sendKey:alt pressed:NO];
            break;
        }
        case 6: [self endWithMessage:nil]; break;
        case 7: [GFSettings setHideInputButtons:![GFSettings hideInputButtons]]; [self updateInputMode]; break;
        default: break;
    }
}

- (void)showToast:(NSString *)text
{
    self.toastLabel.text = text;
    self.toastLabel.hidden = NO;
    [self.view setNeedsLayout];
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(hideToast) object:nil];
    [self performSelector:@selector(hideToast) withObject:nil afterDelay:3.0];
}

- (void)hideToast
{
    self.toastLabel.hidden = YES;
}

- (void)actionSheet:(UIActionSheet *)sheet didDismissWithButtonIndex:(NSInteger)index
{
    self.streamMenu = nil;
    BOOL show = self.keyboardAfterMenu;self.keyboardAfterMenu = NO;
    if(show && !self.finished && self.view.window) [self showKeyboard];
}

#pragma mark - Keyboard

- (void)tapKey:(GFKeyStroke)key
{
    [self.peer sendKey:key pressed:YES];
    [self.peer sendKey:key pressed:NO];
}

- (void)typeCharacter:(unichar)c
{
    GFKeyStroke key;
    if (![GFInputProtocol keyStroke:&key forCharacter:c]) return;
    if (key.modifiers & 0x01) [self.peer sendKey:[GFInputProtocol keyNamed:@"shift"] pressed:YES];
    [self tapKey:key];
    if (key.modifiers & 0x01) [self.peer sendKey:[GFInputProtocol keyNamed:@"shift"] pressed:NO];
}

- (void)accessoryKey:(UIBarButtonItem *)item
{
    [self tapKey:[GFInputProtocol keyNamed:item.accessibilityLabel]];
}

- (void)hideKeyboard
{
    [self.keyInput resignFirstResponder];
}

#pragma mark - Mouse

- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)recognizer
{
    return self.mouseMode && (self.inputPreview || self.peer.inputReady);
}

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)a shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)b
{
    return [a isKindOfClass:[UILongPressGestureRecognizer class]] || [b isKindOfClass:[UILongPressGestureRecognizer class]];
}

- (void)mousePan:(UIPanGestureRecognizer *)pan
{
    CGPoint p = [pan locationInView:self.videoView];
    if (pan.state == UIGestureRecognizerStateBegan) { self.lastPan = p; return; }
    if (pan.state != UIGestureRecognizerStateChanged) return;
    CGFloat sens = [GFSettings mouseSensitivity] * [UIScreen mainScreen].scale;
    CGFloat fx = (p.x - self.lastPan.x) * sens + self.mouseRemainderX;
    CGFloat fy = (p.y - self.lastPan.y) * sens + self.mouseRemainderY;
    int dx = (int)fx, dy = (int)fy;
    self.mouseRemainderX = fx - dx;
    self.mouseRemainderY = fy - dy;
    self.lastPan = p;
    if (dx || dy) [self.peer sendMouseMoveDX:dx dy:dy];
}

- (void)mouseTap:(UITapGestureRecognizer *)tap
{
    [self.peer sendMouseButton:1 pressed:YES];
    [self.peer sendMouseButton:1 pressed:NO];
}

- (void)mouseRightTap:(UITapGestureRecognizer *)tap
{
    [self.peer sendMouseButton:3 pressed:YES];
    [self.peer sendMouseButton:3 pressed:NO];
}

- (void)mouseHold:(UILongPressGestureRecognizer *)hold
{
    if (hold.state == UIGestureRecognizerStateBegan) {
        self.heldMouseButton = YES;
        [self.peer sendMouseButton:1 pressed:YES];
        self.lastPan = [hold locationInView:self.videoView];
    } else if (hold.state == UIGestureRecognizerStateChanged) {
        CGPoint p = [hold locationInView:self.videoView];
        CGFloat sens = [GFSettings mouseSensitivity] * [UIScreen mainScreen].scale;
        int dx = (int)((p.x - self.lastPan.x) * sens), dy = (int)((p.y - self.lastPan.y) * sens);
        if (dx || dy) { [self.peer sendMouseMoveDX:dx dy:dy]; self.lastPan = p; }
    } else if (hold.state == UIGestureRecognizerStateEnded || hold.state == UIGestureRecognizerStateCancelled) {
        [self releasePointer];
    }
}

- (void)mouseWheel:(UIPanGestureRecognizer *)pan
{
    if (pan.state != UIGestureRecognizerStateChanged) return;
    CGPoint t = [pan translationInView:self.videoView];
    if (fabs(t.y) >= 20) {
        [self.peer sendMouseWheel:t.y < 0 ? -120 : 120];
        [pan setTranslation:CGPointZero inView:self.videoView];
    }
}

#pragma mark - Debug

- (void)debugCommand:(NSString *)command params:(NSDictionary *)params
{
    if([command isEqualToString:@"inputpreview"]) { self.inputPreview = YES;return; }
    if([command isEqualToString:@"menuitem"]) {
        // Newer UIKit presents legacy sheets in a shim window, outside the
        // app's normal view traversal. Exercise the same sheet delegate safely.
        UIActionSheet *sheet = self.streamMenu;
        NSInteger index = [[params objectForKey:@"index"] integerValue];
        if(sheet.visible && index >= 0 && index < sheet.numberOfButtons) {
            [self actionSheet:sheet clickedButtonAtIndex:index];
            [sheet dismissWithClickedButtonIndex:index animated:NO];
        }
        return;
    }
    if([command isEqualToString:@"inputtest"]) {
        GFInputProtocol *wire = [[GFInputProtocol alloc] init];
        GFKeyStroke key;[GFInputProtocol keyStroke:&key forCharacter:'a'];
        static const uint8_t expected[] = {3,0,0,0,0,0x41,0,0,0,0,0,0,0,0,0,0,0,1};
        wire.protocolVersion = 2;
        NSData *packet = [wire key:key pressed:YES timestamp:1];
        BOOL legacy = [packet isEqualToData:[NSData dataWithBytes:expected length:sizeof(expected)]];
        wire.protocolVersion = 3;
        NSData *wrapped = [wire key:key pressed:YES timestamp:1];
        const uint8_t *bytes = wrapped.bytes;
        BOOL modern = wrapped.length == 28 && bytes[0] == 0x23 && bytes[8] == 1 && bytes[9] == 0x22 && [[wrapped subdataWithRange:NSMakeRange(10,18)] isEqualToData:packet];
        [[GFUtils JSONDataFromObject:@{@"legacyKeyboard":@(legacy), @"version3Keyboard":@(modern)}] writeToFile:[NSTemporaryDirectory() stringByAppendingPathComponent:@"input-test.json"] atomically:YES];return;
    }
    if([command isEqualToString:@"frame"]) {
        // App layer snapshots omit OpenGL video. Copy one decoded frame for diagnostics.
        CVPixelBufferRef frame = [self.decoder copyLatestFrame];
        if (!frame) return;
        CVPixelBufferLockBaseAddress(frame, kCVPixelBufferLock_ReadOnly);
        CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
        CGContextRef ctx = CGBitmapContextCreate(CVPixelBufferGetBaseAddress(frame), CVPixelBufferGetWidth(frame), CVPixelBufferGetHeight(frame), 8, CVPixelBufferGetBytesPerRow(frame), space, kCGBitmapByteOrder32Little | kCGImageAlphaPremultipliedFirst);
        if(ctx) {
            CGImageRef image = CGBitmapContextCreateImage(ctx);
            if(image) { [UIImagePNGRepresentation([UIImage imageWithCGImage:image]) writeToFile:[NSTemporaryDirectory() stringByAppendingPathComponent:@"stream-frame.png"] atomically:YES];CGImageRelease(image); }
            CGContextRelease(ctx);
        }
        CGColorSpaceRelease(space);
        CVPixelBufferUnlockBaseAddress(frame, kCVPixelBufferLock_ReadOnly);CVPixelBufferRelease(frame);return;
    }
    if([command isEqualToString:@"inputstate"]) {
        NSDictionary *state = @{@"inputReady":@(self.peer.inputReady), @"inputButtonsHidden":@(self.keyboardButton.hidden && self.inputModeButton.hidden), @"preview":@(self.inputPreview), @"mouseMode":@(self.mouseMode), @"keyboardFocused":@([self.keyInput isFirstResponder]), @"gamepadHidden":@(self.gamepad.hidden), @"heldMouseButton":@(self.heldMouseButton), @"keyboardButton":NSStringFromCGRect(self.keyboardButton.frame), @"modeButton":NSStringFromCGRect(self.inputModeButton.frame), @"menuButton":NSStringFromCGRect(self.menuButton.frame)};
        [[GFUtils JSONDataFromObject:state] writeToFile:[NSTemporaryDirectory() stringByAppendingPathComponent:@"gfn6-input-state.json"] atomically:YES];return;
    }
    if ([command isEqualToString:@"key"]) {
        [self tapKey:[GFInputProtocol keyNamed:[params objectForKey:@"name"] ?: @"escape"]];
    } else if ([command isEqualToString:@"type"]) {
        NSString *text = [params objectForKey:@"text"] ?: @"";
        for (NSUInteger i = 0; i < text.length; i++) [self typeCharacter:[text characterAtIndex:i]];
    } else if ([command isEqualToString:@"pad"]) {
        GFGamepadState s;
        memset(&s, 0, sizeof(s));
        s.buttons = (uint16_t)strtoul([[params objectForKey:@"buttons"] ?: @"0" UTF8String], NULL, 0);
        s.leftX = (int16_t)[[params objectForKey:@"lx"] intValue];
        s.leftY = (int16_t)[[params objectForKey:@"ly"] intValue];
        [self.peer sendGamepad:s];
        double hold = [[params objectForKey:@"hold"] doubleValue] ?: 0.2;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(hold * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            GFGamepadState zero;
            memset(&zero, 0, sizeof(zero));
            [self.peer sendGamepad:zero];
        });
    } else if ([command isEqualToString:@"mouse"]) {
        [self.peer sendMouseMoveDX:[[params objectForKey:@"dx"] intValue] dy:[[params objectForKey:@"dy"] intValue]];
        if ([[params objectForKey:@"click"] boolValue]) { [self.peer sendMouseButton:1 pressed:YES]; [self.peer sendMouseButton:1 pressed:NO]; }
    } else if ([command isEqualToString:@"keyframe"]) {
        [self.peer requestKeyframe];
    } else if ([command isEqualToString:@"quit"]) {
        [self endWithMessage:nil];
    }
}

- (NSString *)debugDescription
{
    return [NSString stringWithFormat:@"stream %@ connected=%d input=%d firstFrame=%d decoded=%llu errors=%llu dropped=%llu decodeMs=%.1f drawn=%llu audioDecoded=%llu concealed=%llu underruns=%llu stats=%@",
            self.session.sessionId, self.peer.isConnected, self.peer.inputReady, self.gotFirstFrame, self.decoder.decodedFrames, self.decoder.errors,
            self.decoder.droppedInputs, self.decoder.averageDecodeMs, self.videoView.framesDrawn, self.audio.decoded, self.audio.concealed, self.audio.underruns, self.lastStats];
}

@end
