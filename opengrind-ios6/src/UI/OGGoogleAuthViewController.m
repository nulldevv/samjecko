#import "OGGoogleAuthViewController.h"
#import "OGTheme.h"
#import "OGCommon.h"
#import "OGAuth.h"
#import "OGLocalAuthServer.h"
#import "OGOAuthURLProtocol.h"
#import "OGQRGenerator.h"
#import "TNHTTP.h"
#import "TNUtils.h"
#import <QuartzCore/QuartzCore.h>

static NSString * const kOGGoogleTVClientID = @"861556708454-d6dlm3lh05idd8npek18k6be8ba3oc68.apps.googleusercontent.com";

@interface OGGoogleAuthViewController () <UIWebViewDelegate, UITextFieldDelegate>
@property (nonatomic, strong) UISegmentedControl *modeControl;
@property (nonatomic, strong) UIView *handoffContainer;
@property (nonatomic, strong) UIView *webContainer;
@property (nonatomic, strong) UIView *deviceContainer;

// Handoff / QR / Paste views
@property (nonatomic, strong) OGLocalAuthServer *localServer;
@property (nonatomic, strong) UIScrollView *handoffScroll;
@property (nonatomic, strong) UILabel *handoffURLLabel;
@property (nonatomic, strong) UIImageView *handoffQRView;
@property (nonatomic, strong) UITextField *tokenField;
@property (nonatomic, strong) UILabel *statusLabel;

// In-App WebView
@property (nonatomic, strong) UIWebView *webView;
@property (nonatomic, strong) UIActivityIndicatorView *webSpinner;

// Device Code views
@property (nonatomic, strong) UIScrollView *deviceScroll;
@property (nonatomic, strong) UILabel *deviceCodeLabel;
@property (nonatomic, strong) UILabel *deviceStatusLabel;
@property (nonatomic, strong) UIImageView *deviceQRView;
@property (nonatomic, strong) UITextField *customClientIdField;
@property (nonatomic, strong) UITextField *customClientSecretField;
@property (nonatomic, copy) NSString *deviceCode;
@property (nonatomic, copy) NSString *verificationURL;
@property (nonatomic) NSTimeInterval pollInterval;
@property (nonatomic, strong) NSTimer *pollTimer;

@property (nonatomic) BOOL authenticating;
@end

@implementation OGGoogleAuthViewController

- (void)dealloc
{
    [self stopAllAuthHelpers];
}

- (void)stopAllAuthHelpers
{
    [self.localServer stop];
    self.localServer = nil;
    [OGOAuthURLProtocol endSession];
    [self.pollTimer invalidate];
    self.pollTimer = nil;
    if (self.webView) {
        self.webView.delegate = nil;
        [self.webView stopLoading];
    }
}

- (void)viewDidLoad
{
    [super viewDidLoad];
    self.title = L(@"Sign in with Google");
    self.view.backgroundColor = [OGTheme obsidianBg];
    if ([self respondsToSelector:@selector(setEdgesForExtendedLayout:)]) {
        // Guard for iOS 7+ so bars never overlap content
        [self setValue:@(0) forKey:@"edgesForExtendedLayout"];
    }

    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:L(@"Paste")
                                                                              style:UIBarButtonItemStylePlain
                                                                             target:self
                                                                             action:@selector(onPasteClipboard)];

    CGFloat w = self.view.bounds.size.width;
    UIView *segWrap = [[UIView alloc] initWithFrame:CGRectMake(0, 0, w, 46)];
    segWrap.backgroundColor = [OGTheme elevatedBg];
    segWrap.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    UIView *line = [[UIView alloc] initWithFrame:CGRectMake(0, 45, w, 1)];
    line.backgroundColor = [OGTheme hairline];
    line.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    [segWrap addSubview:line];

    self.modeControl = [[UISegmentedControl alloc] initWithItems:@[L(@"Wi-Fi / QR"), L(@"WebView"), L(@"Device Code")]];
    self.modeControl.frame = CGRectMake(12, 8, w - 24, 30);
    self.modeControl.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    self.modeControl.segmentedControlStyle = UISegmentedControlStyleBar;
    self.modeControl.tintColor = [OGTheme gold];
    self.modeControl.selectedSegmentIndex = MIN(2, MAX(0, self.initialMode));
    [self.modeControl addTarget:self action:@selector(onModeChanged:) forControlEvents:UIControlEventValueChanged];
    [segWrap addSubview:self.modeControl];
    [self.view addSubview:segWrap];

    CGRect bodyFrame = CGRectMake(0, 46, w, self.view.bounds.size.height - 46);
    self.handoffContainer = [[UIView alloc] initWithFrame:bodyFrame];
    self.handoffContainer.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [self.view addSubview:self.handoffContainer];

    self.webContainer = [[UIView alloc] initWithFrame:bodyFrame];
    self.webContainer.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [self.view addSubview:self.webContainer];

    self.deviceContainer = [[UIView alloc] initWithFrame:bodyFrame];
    self.deviceContainer.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [self.view addSubview:self.deviceContainer];

    [self buildHandoffUI];
    [self buildWebUI];
    [self buildDeviceCodeUI];
    [self switchToMode:self.modeControl.selectedSegmentIndex];
}

- (void)viewWillDisappear:(BOOL)animated
{
    [super viewWillDisappear:animated];
    if ([self isMovingFromParentViewController]) {
        [self stopAllAuthHelpers];
    }
}

#pragma mark - Mode Switching

- (void)onModeChanged:(id)sender
{
    [self.view endEditing:YES];
    [self switchToMode:self.modeControl.selectedSegmentIndex];
}

- (void)switchToMode:(NSInteger)idx
{
    self.handoffContainer.hidden = (idx != 0);
    self.webContainer.hidden = (idx != 1);
    self.deviceContainer.hidden = (idx != 2);

    if (idx == 0) {
        [self ensureLocalServerRunning];
    } else if (idx == 1) {
        [self startInAppWebOAuth];
    } else if (idx == 2) {
        if (!self.deviceCode.length) {
            [self requestDeviceCode];
        }
    }
}

#pragma mark - Mode 0: Wi-Fi Handoff + QR + Paste

- (void)buildHandoffUI
{
    CGFloat w = self.handoffContainer.bounds.size.width;
    self.handoffScroll = [[UIScrollView alloc] initWithFrame:self.handoffContainer.bounds];
    self.handoffScroll.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [self.handoffContainer addSubview:self.handoffScroll];

    CGFloat y = 14;
    UILabel *intro = [[UILabel alloc] initWithFrame:CGRectMake(16, y, w - 32, 54)];
    intro.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    intro.backgroundColor = [UIColor clearColor];
    intro.font = [UIFont systemFontOfSize:13.0f];
    intro.textColor = [OGTheme textSecondary];
    intro.numberOfLines = 0;
    intro.text = L(@"Open this address on a modern phone or computer on the same Wi-Fi to authorize Google Sign-In, or paste an OAuth ya29 token below.");
    [self.handoffScroll addSubview:intro];
    y += 60;

    UIView *card = [[UIView alloc] initWithFrame:CGRectMake(16, y, w - 32, 244)];
    card.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    card.backgroundColor = [OGTheme cardBg];
    card.layer.cornerRadius = 10.0f;
    card.layer.borderColor = [OGTheme hairline].CGColor;
    card.layer.borderWidth = 1.0f;
    [self.handoffScroll addSubview:card];

    self.handoffQRView = [[UIImageView alloc] initWithFrame:CGRectMake((card.bounds.size.width - 168) * 0.5f, 14, 168, 168)];
    self.handoffQRView.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin;
    self.handoffQRView.backgroundColor = [UIColor whiteColor];
    self.handoffQRView.layer.cornerRadius = 6.0f;
    self.handoffQRView.clipsToBounds = YES;
    [card addSubview:self.handoffQRView];

    self.handoffURLLabel = [[UILabel alloc] initWithFrame:CGRectMake(10, 190, card.bounds.size.width - 20, 42)];
    self.handoffURLLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    self.handoffURLLabel.backgroundColor = [UIColor clearColor];
    [OGTheme setAlignment:UITextAlignmentCenter onLabel:self.handoffURLLabel];
    self.handoffURLLabel.font = [UIFont boldSystemFontOfSize:15.0f];
    self.handoffURLLabel.textColor = [OGTheme gold];
    self.handoffURLLabel.numberOfLines = 2;
    self.handoffURLLabel.text = L(@"Starting Wi-Fi receiver...");
    [card addSubview:self.handoffURLLabel];
    y += 258;

    self.tokenField = [[UITextField alloc] initWithFrame:CGRectMake(16, y, w - 32, 38)];
    self.tokenField.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    self.tokenField.backgroundColor = [OGTheme elevatedBg];
    self.tokenField.textColor = [OGTheme textPrimary];
    self.tokenField.font = [UIFont systemFontOfSize:13.0f];
    self.tokenField.borderStyle = UITextBorderStyleRoundedRect;
    self.tokenField.layer.borderColor = [OGTheme hairline].CGColor;
    self.tokenField.layer.borderWidth = 1.0f;
    self.tokenField.layer.cornerRadius = 7.0f;
    self.tokenField.autocorrectionType = UITextAutocorrectionTypeNo;
    self.tokenField.autocapitalizationType = UITextAutocapitalizationTypeNone;
    self.tokenField.clearButtonMode = UITextFieldViewModeWhileEditing;
    self.tokenField.placeholder = @"ya29.a0... or redirect URL with access_token";
    self.tokenField.delegate = self;
    [self.handoffScroll addSubview:self.tokenField];
    y += 48;

    UIButton *pasteBtn = [UIButton buttonWithType:UIButtonTypeCustom];
    pasteBtn.frame = CGRectMake(16, y, (w - 40) * 0.45f, 40);
    pasteBtn.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleRightMargin;
    [OGTheme styleDarkButton:pasteBtn];
    [pasteBtn setTitle:L(@"Paste Clipboard") forState:UIControlStateNormal];
    [pasteBtn addTarget:self action:@selector(onPasteClipboard) forControlEvents:UIControlEventTouchUpInside];
    [self.handoffScroll addSubview:pasteBtn];

    UIButton *submitBtn = [UIButton buttonWithType:UIButtonTypeCustom];
    submitBtn.frame = CGRectMake(16 + (w - 40) * 0.45f + 8, y, (w - 40) * 0.55f, 40);
    submitBtn.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleLeftMargin;
    [OGTheme styleGoldButton:submitBtn];
    [submitBtn setTitle:L(@"Sign In") forState:UIControlStateNormal];
    [submitBtn addTarget:self action:@selector(onSubmitManualToken) forControlEvents:UIControlEventTouchUpInside];
    [self.handoffScroll addSubview:submitBtn];
    y += 50;

    self.statusLabel = [[UILabel alloc] initWithFrame:CGRectMake(16, y, w - 32, 40)];
    self.statusLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    self.statusLabel.backgroundColor = [UIColor clearColor];
    self.statusLabel.textColor = [OGTheme goldLight];
    self.statusLabel.font = [UIFont systemFontOfSize:13.0f];
    self.statusLabel.numberOfLines = 0;
    [OGTheme setAlignment:UITextAlignmentCenter onLabel:self.statusLabel];
    [self.handoffScroll addSubview:self.statusLabel];

    self.handoffScroll.contentSize = CGSizeMake(w, y + 60);
}

- (void)ensureLocalServerRunning
{
    if (!self.localServer) {
        self.localServer = [[OGLocalAuthServer alloc] init];
        __weak typeof(self) weakSelf = self;
        BOOL ok = [self.localServer startOnPreferredPort:8787 onToken:^(NSString *kind, NSString *token) {
            OGMain(^{
                [weakSelf handleReceivedToken:token kind:kind];
            });
        }];
        if (ok && self.localServer.serverURLString.length) {
            NSString *url = self.localServer.serverURLString;
            self.handoffURLLabel.text = [NSString stringWithFormat:@"%@\n(%@)", url, L(@"Same Wi-Fi network")];
            self.handoffQRView.image = [OGQRGenerator qrImageForString:url size:168.0f];
        } else {
            self.handoffURLLabel.text = L(@"Could not bind local Wi-Fi port.\nConnect to Wi-Fi or paste a token below.");
        }
    }
}

#pragma mark - Mode 1: In-App WebView via OGOAuthURLProtocol

- (void)buildWebUI
{
    CGFloat w = self.webContainer.bounds.size.width;
    CGFloat h = self.webContainer.bounds.size.height;

    UIView *bar = [[UIView alloc] initWithFrame:CGRectMake(0, 0, w, 38)];
    bar.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    bar.backgroundColor = [OGTheme cardBg];
    [self.webContainer addSubview:bar];

    UIButton *backBtn = [UIButton buttonWithType:UIButtonTypeCustom];
    backBtn.frame = CGRectMake(8, 5, 62, 28);
    [OGTheme styleDarkButton:backBtn];
    [backBtn setTitle:L(@"Back") forState:UIControlStateNormal];
    [backBtn addTarget:self action:@selector(onWebBack) forControlEvents:UIControlEventTouchUpInside];
    [bar addSubview:backBtn];

    UIButton *reloadBtn = [UIButton buttonWithType:UIButtonTypeCustom];
    reloadBtn.frame = CGRectMake(76, 5, 72, 28);
    [OGTheme styleDarkButton:reloadBtn];
    [reloadBtn setTitle:L(@"Reload") forState:UIControlStateNormal];
    [reloadBtn addTarget:self action:@selector(onWebReload) forControlEvents:UIControlEventTouchUpInside];
    [bar addSubview:reloadBtn];

    self.webSpinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleWhite];
    self.webSpinner.frame = CGRectMake(w - 34, 9, 20, 20);
    self.webSpinner.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
    self.webSpinner.hidesWhenStopped = YES;
    [bar addSubview:self.webSpinner];

    self.webView = [[UIWebView alloc] initWithFrame:CGRectMake(0, 38, w, h - 38)];
    self.webView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.webView.backgroundColor = [OGTheme obsidianBg];
    self.webView.scalesPageToFit = YES;
    self.webView.delegate = self;
    [self.webContainer addSubview:self.webView];
}

- (void)startInAppWebOAuth
{
    __weak typeof(self) weakSelf = self;
    [OGOAuthURLProtocol beginSessionWithMode:OGOAuthProtocolModeGoogle callback:^(NSString *token, NSString *errorMessage) {
        if (token.length) {
            [weakSelf handleReceivedToken:token kind:@"google"];
        } else if (errorMessage.length) {
            [TNUtils alertWithTitle:L(@"Google Sign-In") message:errorMessage];
        }
    }];
    NSURLRequest *req = [NSURLRequest requestWithURL:[NSURL URLWithString:@"https://web.grindr.com/"]];
    [self.webView loadRequest:req];
}

- (void)onWebBack { [self.webView goBack]; }
- (void)onWebReload { [self.webView loadRequest:[NSURLRequest requestWithURL:[NSURL URLWithString:@"https://web.grindr.com/"]]]; }

- (BOOL)webView:(UIWebView *)webView shouldStartLoadWithRequest:(NSURLRequest *)request navigationType:(UIWebViewNavigationType)navigationType
{
    NSString *abs = request.URL.absoluteString ?: @"";
    NSString *tok = [OGOAuthURLProtocol extractAccessTokenFromString:abs];
    if (tok.length) {
        [self handleReceivedToken:tok kind:@"google"];
        return NO;
    }
    return YES;
}

- (void)webViewDidStartLoad:(UIWebView *)webView { [self.webSpinner startAnimating]; }
- (void)webViewDidFinishLoad:(UIWebView *)webView { [self.webSpinner stopAnimating]; }
- (void)webView:(UIWebView *)webView didFailLoadWithError:(NSError *)error
{
    [self.webSpinner stopAnimating];
}

#pragma mark - Mode 2: Google Device Code Flow

- (void)buildDeviceCodeUI
{
    CGFloat w = self.deviceContainer.bounds.size.width;
    self.deviceScroll = [[UIScrollView alloc] initWithFrame:self.deviceContainer.bounds];
    self.deviceScroll.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [self.deviceContainer addSubview:self.deviceScroll];

    CGFloat y = 14;
    UILabel *desc = [[UILabel alloc] initWithFrame:CGRectMake(16, y, w - 32, 44)];
    desc.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    desc.backgroundColor = [UIColor clearColor];
    desc.font = [UIFont systemFontOfSize:13.0f];
    desc.textColor = [OGTheme textSecondary];
    desc.numberOfLines = 0;
    desc.text = L(@"Authorize OGrind at google.com/device from any browser and enter the code below:");
    [self.deviceScroll addSubview:desc];
    y += 50;

    UIView *codeCard = [[UIView alloc] initWithFrame:CGRectMake(16, y, w - 32, 232)];
    codeCard.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    codeCard.backgroundColor = [OGTheme cardBg];
    codeCard.layer.cornerRadius = 10.0f;
    codeCard.layer.borderColor = [OGTheme hairline].CGColor;
    codeCard.layer.borderWidth = 1.0f;
    [self.deviceScroll addSubview:codeCard];

    self.deviceCodeLabel = [[UILabel alloc] initWithFrame:CGRectMake(10, 12, codeCard.bounds.size.width - 20, 42)];
    self.deviceCodeLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    self.deviceCodeLabel.backgroundColor = [UIColor clearColor];
    [OGTheme setAlignment:UITextAlignmentCenter onLabel:self.deviceCodeLabel];
    self.deviceCodeLabel.font = [UIFont boldSystemFontOfSize:28.0f];
    self.deviceCodeLabel.textColor = [OGTheme gold];
    self.deviceCodeLabel.text = @"....-....";
    [codeCard addSubview:self.deviceCodeLabel];

    self.deviceQRView = [[UIImageView alloc] initWithFrame:CGRectMake((codeCard.bounds.size.width - 130) * 0.5f, 60, 130, 130)];
    self.deviceQRView.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin;
    self.deviceQRView.backgroundColor = [UIColor whiteColor];
    self.deviceQRView.layer.cornerRadius = 6.0f;
    self.deviceQRView.clipsToBounds = YES;
    self.deviceQRView.image = [OGQRGenerator qrImageForString:@"https://www.google.com/device" size:130.0f];
    [codeCard addSubview:self.deviceQRView];

    self.deviceStatusLabel = [[UILabel alloc] initWithFrame:CGRectMake(10, 198, codeCard.bounds.size.width - 20, 26)];
    self.deviceStatusLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    self.deviceStatusLabel.backgroundColor = [UIColor clearColor];
    [OGTheme setAlignment:UITextAlignmentCenter onLabel:self.deviceStatusLabel];
    self.deviceStatusLabel.font = [UIFont systemFontOfSize:12.0f];
    self.deviceStatusLabel.textColor = [OGTheme textSecondary];
    self.deviceStatusLabel.text = @"https://www.google.com/device";
    [codeCard addSubview:self.deviceStatusLabel];
    y += 244;

    UIButton *copyBtn = [UIButton buttonWithType:UIButtonTypeCustom];
    copyBtn.frame = CGRectMake(16, y, (w - 40) * 0.48f, 38);
    copyBtn.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleRightMargin;
    [OGTheme styleDarkButton:copyBtn];
    [copyBtn setTitle:L(@"Copy & Open Safari") forState:UIControlStateNormal];
    [copyBtn addTarget:self action:@selector(onOpenDeviceURL) forControlEvents:UIControlEventTouchUpInside];
    [self.deviceScroll addSubview:copyBtn];

    UIButton *newCodeBtn = [UIButton buttonWithType:UIButtonTypeCustom];
    newCodeBtn.frame = CGRectMake(16 + (w - 40) * 0.52f, y, (w - 40) * 0.48f, 38);
    newCodeBtn.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleLeftMargin;
    [OGTheme styleGoldButton:newCodeBtn];
    [newCodeBtn setTitle:L(@"New Code") forState:UIControlStateNormal];
    [newCodeBtn addTarget:self action:@selector(requestDeviceCode) forControlEvents:UIControlEventTouchUpInside];
    [self.deviceScroll addSubview:newCodeBtn];
    y += 50;

    self.customClientIdField = [[UITextField alloc] initWithFrame:CGRectMake(16, y, w - 32, 34)];
    self.customClientIdField.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    self.customClientIdField.backgroundColor = [OGTheme elevatedBg];
    self.customClientIdField.textColor = [OGTheme textPrimary];
    self.customClientIdField.font = [UIFont systemFontOfSize:12.0f];
    self.customClientIdField.borderStyle = UITextBorderStyleRoundedRect;
    self.customClientIdField.placeholder = @"Optional custom OAuth Client ID (TV/Desktop)";
    self.customClientIdField.delegate = self;
    [self.deviceScroll addSubview:self.customClientIdField];
    y += 42;

    self.customClientSecretField = [[UITextField alloc] initWithFrame:CGRectMake(16, y, w - 32, 34)];
    self.customClientSecretField.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    self.customClientSecretField.backgroundColor = [OGTheme elevatedBg];
    self.customClientSecretField.textColor = [OGTheme textPrimary];
    self.customClientSecretField.font = [UIFont systemFontOfSize:12.0f];
    self.customClientSecretField.borderStyle = UITextBorderStyleRoundedRect;
    self.customClientSecretField.placeholder = @"Optional OAuth Client Secret (if required)";
    self.customClientSecretField.delegate = self;
    [self.deviceScroll addSubview:self.customClientSecretField];
    y += 50;

    self.deviceScroll.contentSize = CGSizeMake(w, y);
}

- (NSString *)activeDeviceClientId
{
    NSString *custom = [self.customClientIdField.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    return custom.length ? custom : kOGGoogleTVClientID;
}

- (void)requestDeviceCode
{
    [self.pollTimer invalidate];
    self.pollTimer = nil;
    self.deviceCodeLabel.text = L(@"Requesting...");
    self.deviceStatusLabel.text = L(@"Contacting accounts service...");

    [TNHTTP postForm:@"https://oauth2.googleapis.com/device/code"
              fields:@{@"client_id": [self activeDeviceClientId], @"scope": @"email profile"}
          completion:^(id json, NSInteger status, NSError *error) {
              NSDictionary *d = OGDict(json);
              NSString *uc = OGStr([d objectForKey:@"user_code"]);
              NSString *dc = OGStr([d objectForKey:@"device_code"]);
              NSString *vu = OGStr([d objectForKey:@"verification_url"]) ?: @"https://www.google.com/device";
              NSInteger interval = OGInt([d objectForKey:@"interval"]);
              if (interval < 5) interval = 5;

              if (uc.length && dc.length) {
                  self.deviceCode = dc;
                  self.verificationURL = vu;
                  self.pollInterval = interval;
                  self.deviceCodeLabel.text = uc;
                  self.deviceStatusLabel.text = [NSString stringWithFormat:@"%@ (%@)", vu, L(@"Waiting for approval...")];
                  self.deviceQRView.image = [OGQRGenerator qrImageForString:vu size:130.0f];
                  self.pollTimer = [NSTimer scheduledTimerWithTimeInterval:interval target:self selector:@selector(pollDeviceToken) userInfo:nil repeats:YES];
              } else {
                  self.deviceCodeLabel.text = L(@"Unavailable");
                  NSString *msg = OGStr([d objectForKey:@"error_description"]) ?: error.localizedDescription ?: L(@"Device code rejected.");
                  self.deviceStatusLabel.text = msg;
              }
          }];
}

- (void)pollDeviceToken
{
    if (!self.deviceCode.length || self.authenticating) return;
    NSMutableDictionary *fields = [NSMutableDictionary dictionaryWithObjectsAndKeys:
                                   [self activeDeviceClientId], @"client_id",
                                   self.deviceCode, @"device_code",
                                   @"urn:ietf:params:oauth:grant-type:device_code", @"grant_type",
                                   nil];
    NSString *secret = [self.customClientSecretField.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (secret.length > 0) {
        [fields setObject:secret forKey:@"client_secret"];
    }

    [TNHTTP postForm:@"https://oauth2.googleapis.com/token" fields:fields completion:^(id json, NSInteger status, NSError *error) {
        NSDictionary *d = OGDict(json);
        NSString *tok = OGStr([d objectForKey:@"access_token"]);
        if (tok.length > 0) {
            [self.pollTimer invalidate];
            self.pollTimer = nil;
            self.deviceStatusLabel.text = L(@"Authorized! Exchanging session...");
            [self handleReceivedToken:tok kind:@"google"];
            return;
        }
        NSString *errCode = OGStr([d objectForKey:@"error"]);
        if ([errCode isEqualToString:@"authorization_pending"] || [errCode isEqualToString:@"slow_down"]) {
            return;
        }
        if (errCode.length > 0) {
            [self.pollTimer invalidate];
            self.pollTimer = nil;
            NSString *desc = OGStr([d objectForKey:@"error_description"]) ?: errCode;
            self.deviceStatusLabel.text = [NSString stringWithFormat:@"%@ (Use Wi-Fi / QR tab)", desc];
        }
    }];
}

- (void)onOpenDeviceURL
{
    if (self.deviceCodeLabel.text.length && ![self.deviceCodeLabel.text isEqualToString:@"....-...."]) {
        [UIPasteboard generalPasteboard].string = self.deviceCodeLabel.text;
    }
    NSURL *u = [NSURL URLWithString:self.verificationURL.length ? self.verificationURL : @"https://www.google.com/device"];
    [[UIApplication sharedApplication] openURL:u];
}

#pragma mark - Token Exchange

- (void)onPasteClipboard
{
    NSString *clip = [UIPasteboard generalPasteboard].string ?: @"";
    NSString *extracted = [OGOAuthURLProtocol extractAccessTokenFromString:clip];
    NSString *val = extracted.length ? extracted : [clip stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (!val.length) {
        [TNUtils alertWithTitle:L(@"Clipboard") message:L(@"Clipboard does not contain a token or URL.")];
        return;
    }
    self.tokenField.text = val;
    [self.modeControl setSelectedSegmentIndex:0];
    [self switchToMode:0];
}

- (void)onSubmitManualToken
{
    [self.view endEditing:YES];
    NSString *raw = [self.tokenField.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    NSString *extracted = [OGOAuthURLProtocol extractAccessTokenFromString:raw];
    NSString *tok = extracted.length ? extracted : raw;
    if (!tok.length) {
        [TNUtils alertWithTitle:L(@"Token Required") message:L(@"Paste a valid OAuth token first.")];
        return;
    }
    [self handleReceivedToken:tok kind:@"google"];
}

- (void)handleReceivedToken:(NSString *)token kind:(NSString *)kind
{
    if (self.authenticating || !token.length) return;
    self.authenticating = YES;
    self.statusLabel.text = L(@"Creating session...");

    void (^doneBlock)(NSError *) = ^(NSError *error) {
        self.authenticating = NO;
        if (!error) {
            [self stopAllAuthHelpers];
            [self.navigationController dismissViewControllerAnimated:YES completion:nil];
            return;
        }
        self.statusLabel.text = error.localizedDescription;
        [TNUtils alertWithTitle:L(@"Sign-In Failed") message:error.localizedDescription];
    };

    if ([kind isEqualToString:@"facebook"] || [token hasPrefix:@"EAA"]) {
        [[OGAuth shared] loginWithFacebookToken:token completion:doneBlock];
    } else if ([kind isEqualToString:@"authtoken"]) {
        [[OGAuth shared] importSessionWithSessionId:@"" authToken:token profileId:@"" thirdPartyUserId:@"" sessionKind:OGSessionKindGoogle completion:doneBlock];
    } else {
        [[OGAuth shared] loginWithGoogleToken:token completion:doneBlock];
    }
}

- (BOOL)textFieldShouldReturn:(UITextField *)textField
{
    [textField resignFirstResponder];
    return YES;
}

@end
