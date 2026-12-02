#import "S6DeviceLoginViewController.h"
#import "S6DeviceAuth.h"
#import "S6Theme.h"
#import "S6Modern.h"
#import "S6ExternalOpen.h"
#import "S6Common.h"
#import <QuartzCore/QuartzCore.h>

@interface S6DeviceLoginViewController ()
@property (nonatomic, strong) S6DeviceAuth *auth;
@property (nonatomic, strong) UIScrollView *scroll;
@property (nonatomic, strong) UILabel *instructions;
@property (nonatomic, strong) UILabel *code;
@property (nonatomic, strong) UILabel *status;
@property (nonatomic, strong) UILabel *note;
@property (nonatomic, strong) UIButton *openButton;
@property (nonatomic, strong) UIButton *clipboardButton;
@property (nonatomic, strong) UIButton *retryButton;
@property (nonatomic, strong) UIActivityIndicatorView *spinner;
@property (nonatomic, strong) NSTimer *timer;
@end

@implementation S6DeviceLoginViewController
+ (void)presentFrom:(UIViewController *)controller
{
    S6DeviceLoginViewController *screen = [[self alloc] init];
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:screen];
    [[S6Theme shared] applyToNavigationBar:nav.navigationBar];
    nav.modalPresentationStyle = UIModalPresentationFullScreen;
    [controller presentViewController:nav animated:YES completion:nil];
}

- (UILabel *)labelWithFont:(UIFont *)font
{
    UILabel *label = [[UILabel alloc] init];label.font = font;
    label.backgroundColor = [UIColor clearColor];label.textColor = [[S6Theme shared] primaryTextColor];
    label.textAlignment = UITextAlignmentCenter;label.numberOfLines = 0;
    [self.scroll addSubview:label];return label;
}

- (void)viewDidLoad
{
    [super viewDidLoad];S6Theme *theme = [S6Theme shared];
    self.title = L(@"Log in with a code");self.view.backgroundColor = [theme backgroundColor];
    self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:L(@"Cancel") style:UIBarButtonItemStyleBordered target:self action:@selector(close)];
    self.scroll = [[UIScrollView alloc] initWithFrame:self.view.bounds];self.scroll.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.scroll.indicatorStyle = UIScrollViewIndicatorStyleWhite;[self.view addSubview:self.scroll];
    self.instructions = [self labelWithFont:[theme bodyFont]];
    self.instructions.text = L(@"On your phone or computer, open spotify.com/pair, log in to Spotify and enter this code.");
    self.code = [self labelWithFont:[UIFont boldSystemFontOfSize:34]];
    self.code.backgroundColor = [theme panelColor];self.code.layer.cornerRadius = 10;self.code.clipsToBounds = YES;
    self.code.accessibilityLabel = L(@"Login code");
    self.status = [self labelWithFont:[theme bodyFont]];
    self.openButton = [theme greenButtonWithTitle:L(@"Open Spotify pairing")];
    [self.openButton addTarget:self action:@selector(openPairing) forControlEvents:UIControlEventTouchUpInside];[self.scroll addSubview:self.openButton];
    self.clipboardButton = [theme outlineButtonWithTitle:L(@"Copy code")];
    [self.clipboardButton addTarget:self action:@selector(putCodeOnClipboard) forControlEvents:UIControlEventTouchUpInside];[self.scroll addSubview:self.clipboardButton];
    self.retryButton = [theme outlineButtonWithTitle:L(@"Request a new code")];
    [self.retryButton addTarget:self action:@selector(requestCode) forControlEvents:UIControlEventTouchUpInside];[self.scroll addSubview:self.retryButton];
    self.note = [self labelWithFont:[theme smallFont]];self.note.textColor = [theme secondaryTextColor];
    self.note.text = L(@"Your password stays on Spotify. Sixify needs Spotify Premium. Spotify may call this connection “Spotify for Desktop”.");
    self.spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleWhite];[self.scroll addSubview:self.spinner];
    self.auth = [[S6DeviceAuth alloc] init];
    __weak S6DeviceLoginViewController *weakSelf = self;
    self.auth.onChange = ^{ [weakSelf update]; };
    [self requestCode];
}

- (void)viewDidAppear:(BOOL)animated
{
    [super viewDidAppear:animated];
    self.timer = [NSTimer scheduledTimerWithTimeInterval:1 target:self selector:@selector(update) userInfo:nil repeats:YES];
}

- (void)viewDidDisappear:(BOOL)animated
{
    [super viewDidDisappear:animated];[self.timer invalidate];self.timer = nil;
    [self.auth cancel];self.auth.onChange = nil;
}

- (void)viewWillLayoutSubviews
{
    [super viewWillLayoutSubviews];CGFloat width = self.view.bounds.size.width;
    CGFloat w = MIN(width - 40, 480), x = (width - w) / 2, y = 24;
    CGSize text = [self.instructions.text sizeWithFont:self.instructions.font constrainedToSize:CGSizeMake(w, 200)];
    self.instructions.frame = CGRectMake(x,y,w,ceilf(text.height));y += ceilf(text.height)+18;
    self.code.frame = CGRectMake(x,y,w,70);y += 86;
    text = [self.status.text ?: @"" sizeWithFont:self.status.font constrainedToSize:CGSizeMake(w, 250)];
    self.status.frame = CGRectMake(x,y,w,MAX(40,ceilf(text.height)));y += MAX(40,ceilf(text.height))+12;
    self.spinner.center = CGPointMake(width/2,y+10);y += self.spinner.isAnimating ? 32 : 4;
    for(UIButton *button in @[self.openButton,self.clipboardButton,self.retryButton]) {
        if(button.hidden) continue;button.frame=CGRectMake(x,y,w,40);y+=52;
    }
    text = [self.note.text sizeWithFont:self.note.font constrainedToSize:CGSizeMake(w,300)];
    self.note.frame=CGRectMake(x,y+6,w,ceilf(text.height));y+=ceilf(text.height)+30;
    self.scroll.contentSize=CGSizeMake(width,y+S6SafeAreaInsets(self.view).bottom);
}

- (void)requestCode { [self.auth start]; }
- (void)putCodeOnClipboard { if(self.auth.userCode.length) [UIPasteboard generalPasteboard].string=self.auth.userCode; }
- (void)openPairing { if(self.auth.verificationURL) [S6ExternalOpen presentOpenInForURL:self.auth.verificationURL from:self anchor:self.openButton]; }
- (void)close { [self.auth cancel];[self dismissViewControllerAnimated:YES completion:nil]; }

- (void)update
{
    S6DeviceAuthState state = self.auth.state;
    if(state == S6DeviceAuthComplete) { [self close];return; }
    BOOL waiting = state == S6DeviceAuthWaiting;
    self.code.text = self.auth.userCode ?: @"------";
    self.openButton.hidden=self.clipboardButton.hidden=!waiting;
    self.retryButton.hidden=state == S6DeviceAuthRequesting || state == S6DeviceAuthConnecting;
    self.navigationItem.leftBarButtonItem.enabled=state != S6DeviceAuthConnecting;
    if(state == S6DeviceAuthFailed) self.status.text=self.auth.error.localizedDescription;
    else if(state == S6DeviceAuthRequesting) self.status.text=L(@"Requesting a login code…");
    else if(state == S6DeviceAuthConnecting) self.status.text=L(@"Code approved. Connecting to Spotify…");
    else if(waiting) {
        NSInteger seconds=MAX(0,(NSInteger)ceil(self.auth.expiresAt.timeIntervalSinceNow));
        if(seconds==0) self.status.text=L(@"This login code has expired. Request a new code.");
        else self.status.text=[NSString stringWithFormat:L(@"Waiting for Spotify approval. Code expires in %ld:%02ld."),(long)(seconds/60),(long)(seconds%60)];
    }
    self.status.textColor=state == S6DeviceAuthFailed ? [UIColor colorWithRed:1 green:0.55 blue:0.5 alpha:1] : [[S6Theme shared] primaryTextColor];
    if(state == S6DeviceAuthRequesting || waiting || state == S6DeviceAuthConnecting) [self.spinner startAnimating];else [self.spinner stopAnimating];
    [self.view setNeedsLayout];
}
@end
