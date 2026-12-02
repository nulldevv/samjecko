#import "PCComposerViewController.h"
#import "PCCommon.h"
#import "PCTheme.h"
#import "PCHTTPRequest.h"
#import "PCCaptureStore.h"
#import "PCSettings.h"
#import "PCRequestDetailViewController.h"

@interface PCComposerViewController () <UITextFieldDelegate>
@property (nonatomic, strong) UIScrollView *scrollView;
@property (nonatomic, strong) UISegmentedControl *methodSegment;
@property (nonatomic, strong) UITextField *urlField;
@property (nonatomic, strong) UISegmentedControl *engineSegment;
@property (nonatomic, strong) UITextView *headersTextView;
@property (nonatomic, strong) UITextView *bodyTextView;
@property (nonatomic, strong) UIButton *sendButton;
@property (nonatomic, strong) UILabel *statusLabel;
@property (nonatomic) BOOL isSending;
@end

@implementation PCComposerViewController

- (instancetype)init
{
    self = [super init];
    if (self) {
        self.title = L(@"composer_title");
        self.tabBarItem = [[UITabBarItem alloc] initWithTitle:L(@"tab_composer")
                                                        image:[PCTheme tabIconComposer]
                                                          tag:2];
        [[NSNotificationCenter defaultCenter] addObserver:self
                                                 selector:@selector(handleOpenInComposerNotification:)
                                                     name:PCOpenRequestInComposerNotification
                                                   object:nil];
    }
    return self;
}

- (void)dealloc
{
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)viewDidLoad
{
    [super viewDidLoad];
    self.view.backgroundColor = [RetroUIKit groupedTableBackgroundColor];

    UIBarButtonItem *sendNavBtn = [[UIBarButtonItem alloc] initWithTitle:L(@"composer_send")
                                                                   style:UIBarButtonItemStyleDone
                                                                  target:self
                                                                  action:@selector(sendTapped)];
    self.navigationItem.rightBarButtonItem = sendNavBtn;

    UIBarButtonItem *hideKbBtn = [[UIBarButtonItem alloc] initWithTitle:L(@"composer_hide_kb")
                                                                  style:UIBarButtonItemStyleBordered
                                                                 target:self
                                                                 action:@selector(dismissKeyboard)];
    self.navigationItem.leftBarButtonItem = hideKbBtn;

    CGFloat w = self.view.bounds.size.width;
    CGFloat h = self.view.bounds.size.height;

    _scrollView = [[UIScrollView alloc] initWithFrame:CGRectMake(0, 0, w, h)];
    _scrollView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _scrollView.alwaysBounceVertical = YES;
    [self.view addSubview:_scrollView];

    CGFloat y = 10.0f;

    // 1. Method selector
    UILabel *methodLbl = [self sectionLabelWithText:L(@"composer_method") frame:CGRectMake(12, y, w - 24, 18)];
    [_scrollView addSubview:methodLbl];
    y += 20.0f;

    NSArray *methods = [NSArray arrayWithObjects:@"GET", @"POST", @"PUT", @"DELETE", @"HEAD", nil];
    _methodSegment = [[UISegmentedControl alloc] initWithItems:methods];
    _methodSegment.segmentedControlStyle = UISegmentedControlStyleBar;
    _methodSegment.tintColor = [UIColor colorWithRed:0.22f green:0.36f blue:0.56f alpha:1.0f];
    _methodSegment.frame = CGRectMake(12, y, w - 24, 30);
    _methodSegment.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    _methodSegment.selectedSegmentIndex = 1;
    [_scrollView addSubview:_methodSegment];
    y += 38.0f;

    // 2. URL field
    UILabel *urlLbl = [self sectionLabelWithText:L(@"composer_url") frame:CGRectMake(12, y, w - 24, 18)];
    [_scrollView addSubview:urlLbl];
    y += 20.0f;

    _urlField = [[UITextField alloc] initWithFrame:CGRectMake(12, y, w - 24, 34)];
    _urlField.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    _urlField.borderStyle = UITextBorderStyleRoundedRect;
    _urlField.font = [UIFont fontWithName:@"Courier" size:13.0f] ?: [UIFont systemFontOfSize:13.0f];
    _urlField.autocapitalizationType = UITextAutocapitalizationTypeNone;
    _urlField.autocorrectionType = UITextAutocorrectionTypeNo;
    _urlField.keyboardType = UIKeyboardTypeURL;
    _urlField.returnKeyType = UIReturnKeyDone;
    _urlField.clearButtonMode = UITextFieldViewModeWhileEditing;
    _urlField.delegate = self;
    _urlField.text = @"https://httpbin.org/post?client=iOS6&app_ver=2.4.1";
    [_scrollView addSubview:_urlField];
    y += 42.0f;

    // 3. TLS / Transport Engine
    UILabel *engLbl = [self sectionLabelWithText:L(@"composer_engine") frame:CGRectMake(12, y, w - 24, 18)];
    [_scrollView addSubview:engLbl];
    y += 20.0f;

    NSArray *engines = [NSArray arrayWithObjects:L(@"engine_mbedtls"), L(@"engine_system"), nil];
    _engineSegment = [[UISegmentedControl alloc] initWithItems:engines];
    _engineSegment.segmentedControlStyle = UISegmentedControlStyleBar;
    _engineSegment.tintColor = [UIColor colorWithRed:0.22f green:0.36f blue:0.56f alpha:1.0f];
    _engineSegment.frame = CGRectMake(12, y, w - 24, 30);
    _engineSegment.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    _engineSegment.selectedSegmentIndex = 0;
    [_scrollView addSubview:_engineSegment];
    y += 38.0f;

    // 4. Request Headers
    UILabel *hdrLbl = [self sectionLabelWithText:L(@"composer_headers") frame:CGRectMake(12, y, w - 24, 18)];
    [_scrollView addSubview:hdrLbl];
    y += 20.0f;

    _headersTextView = [[UITextView alloc] initWithFrame:CGRectMake(12, y, w - 24, 78)];
    _headersTextView.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    _headersTextView.font = [UIFont fontWithName:@"Courier" size:12.0f] ?: [UIFont systemFontOfSize:12.0f];
    _headersTextView.backgroundColor = [UIColor whiteColor];
    _headersTextView.layer.cornerRadius = 6.0f;
    _headersTextView.layer.borderColor = [[UIColor colorWithWhite:0.75f alpha:1.0f] CGColor];
    _headersTextView.layer.borderWidth = 1.0f;
    _headersTextView.autocapitalizationType = UITextAutocapitalizationTypeNone;
    _headersTextView.autocorrectionType = UITextAutocorrectionTypeNo;
    _headersTextView.text = @"User-Agent: LegacyApp/2.4 CFNetwork/609.1.4 Darwin/13.0.0\nContent-Type: application/x-www-form-urlencoded\nAccept: application/json";
    [_scrollView addSubview:_headersTextView];
    y += 86.0f;

    // 5. POST / Request Body
    UILabel *bodyLbl = [self sectionLabelWithText:L(@"composer_body") frame:CGRectMake(12, y, w - 24, 18)];
    [_scrollView addSubview:bodyLbl];
    y += 20.0f;

    _bodyTextView = [[UITextView alloc] initWithFrame:CGRectMake(12, y, w - 24, 90)];
    _bodyTextView.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    _bodyTextView.font = [UIFont fontWithName:@"Courier" size:12.0f] ?: [UIFont systemFontOfSize:12.0f];
    _bodyTextView.backgroundColor = [UIColor whiteColor];
    _bodyTextView.layer.cornerRadius = 6.0f;
    _bodyTextView.layer.borderColor = [[UIColor colorWithWhite:0.75f alpha:1.0f] CGColor];
    _bodyTextView.layer.borderWidth = 1.0f;
    _bodyTextView.autocapitalizationType = UITextAutocapitalizationTypeNone;
    _bodyTextView.autocorrectionType = UITextAutocorrectionTypeNo;
    _bodyTextView.text = @"username=retro_user&device_id=iPhone5,2&api_token=tok_legacy_99281&format=json";
    [_scrollView addSubview:_bodyTextView];
    y += 100.0f;

    // 6. Send button
    _sendButton = [RetroUIKit glossyButtonWithTitle:L(@"composer_send")
                                               tint:[PCTheme primaryBlue]
                                             height:42.0f];
    _sendButton.frame = CGRectMake(12, y, w - 24, 42);
    _sendButton.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    [_sendButton addTarget:self action:@selector(sendTapped) forControlEvents:UIControlEventTouchUpInside];
    [_scrollView addSubview:_sendButton];
    y += 48.0f;

    _statusLabel = [[UILabel alloc] initWithFrame:CGRectMake(12, y, w - 24, 36)];
    _statusLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    _statusLabel.backgroundColor = [UIColor clearColor];
    _statusLabel.font = [UIFont systemFontOfSize:12.0f];
    _statusLabel.textColor = [UIColor colorWithRed:0.25f green:0.32f blue:0.44f alpha:1.0f];
    _statusLabel.textAlignment = PCTextAlignmentCenter();
    _statusLabel.numberOfLines = 2;
    _statusLabel.text = L(@"composer_tip");
    [_scrollView addSubview:_statusLabel];
    y += 46.0f;

    _scrollView.contentSize = CGSizeMake(w, y + 60.0f);
}

- (UILabel *)sectionLabelWithText:(NSString *)text frame:(CGRect)frame
{
    UILabel *lbl = [[UILabel alloc] initWithFrame:frame];
    lbl.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    lbl.backgroundColor = [UIColor clearColor];
    lbl.font = [UIFont boldSystemFontOfSize:12.0f];
    lbl.textColor = [UIColor colorWithRed:0.22f green:0.28f blue:0.40f alpha:1.0f];
    lbl.text = text;
    return lbl;
}

- (void)dismissKeyboard
{
    [self.view endEditing:YES];
}

- (BOOL)textFieldShouldReturn:(UITextField *)textField
{
    [textField resignFirstResponder];
    return YES;
}

- (void)handleOpenInComposerNotification:(NSNotification *)note
{
    PCRequestRecord *rec = [note object];
    if ([rec isKindOfClass:[PCRequestRecord class]]) {
        [self loadFromRecord:rec];
    }
}

- (void)loadFromRecord:(PCRequestRecord *)record
{
    if (!record) return;
    [self view];

    NSString *m = [record.method uppercaseString] ?: @"GET";
    NSArray *methods = [NSArray arrayWithObjects:@"GET", @"POST", @"PUT", @"DELETE", @"HEAD", nil];
    NSUInteger idx = [methods indexOfObject:m];
    _methodSegment.selectedSegmentIndex = (idx != NSNotFound) ? idx : 0;

    _urlField.text = record.url ?: @"";

    NSMutableString *hdrs = [NSMutableString string];
    for (NSString *k in [record.requestHeaders allKeys]) {
        [hdrs appendFormat:@"%@: %@\n", k, [record.requestHeaders objectForKey:k]];
    }
    _headersTextView.text = hdrs;

    if (record.requestBody && [record.requestBody length] > 0) {
        _bodyTextView.text = [record rawRequestBodyText];
    } else {
        _bodyTextView.text = @"";
    }
}

- (NSDictionary *)parsedHeadersFromInput
{
    NSMutableDictionary *dict = [NSMutableDictionary dictionary];
    NSArray *lines = [_headersTextView.text componentsSeparatedByCharactersInSet:[NSCharacterSet newlineCharacterSet]];
    for (NSString *line in lines) {
        NSRange colon = [line rangeOfString:@":"];
        if (colon.location != NSNotFound && colon.location > 0) {
            NSString *k = [[line substringToIndex:colon.location] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
            NSString *v = [[line substringFromIndex:colon.location + 1] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
            if ([k length] > 0) {
                [dict setObject:v forKey:k];
            }
        }
    }
    return dict;
}

- (void)sendTapped
{
    if (_isSending) return;
    [self dismissKeyboard];

    NSString *urlStr = [_urlField.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if ([urlStr length] == 0) return;
    if ([urlStr rangeOfString:@"://"].location == NSNotFound) {
        urlStr = [@"https://" stringByAppendingString:urlStr];
        _urlField.text = urlStr;
    }

    NSURL *url = [NSURL URLWithString:urlStr];
    if (!url || ![[url host] length]) {
        [RetroUIKit showAlertWithTitle:L(@"app_title") message:L(@"invalid_url")];
        return;
    }

    NSArray *methods = [NSArray arrayWithObjects:@"GET", @"POST", @"PUT", @"DELETE", @"HEAD", nil];
    NSString *method = [methods objectAtIndex:_methodSegment.selectedSegmentIndex];
    NSDictionary *headers = [self parsedHeadersFromInput];
    NSData *bodyData = nil;
    if (![method isEqualToString:@"GET"] && ![method isEqualToString:@"HEAD"] && [_bodyTextView.text length] > 0) {
        bodyData = [_bodyTextView.text dataUsingEncoding:NSUTF8StringEncoding];
    }

    _isSending = YES;
    _statusLabel.text = [NSString stringWithFormat:L(@"composer_sending_fmt"), method, [url host]];

    NSTimeInterval start = [[NSDate date] timeIntervalSince1970];
    BOOL useMbedTLS = (_engineSegment.selectedSegmentIndex == 0);

    if (useMbedTLS) {
        BOOL isHTTPS = ([[url scheme] caseInsensitiveCompare:@"https"] == NSOrderedSame);
        NSString *host = [url host];
        NSString *rewritten = [[PCSettings sharedSettings] rewrittenHostForHost:host];
        NSString *effectiveHost = [rewritten length] ? rewritten : host;

        NSString *path = [[url path] length] ? [url path] : @"/";
        if ([[url query] length] > 0) {
            path = [NSString stringWithFormat:@"%@?%@", path, [url query]];
        }

        PCHTTPRequest *req = [PCHTTPRequest requestWithMethod:method host:effectiveHost path:path];
        req.secure = isHTTPS;
        req.port = [url port] ? [[url port] integerValue] : (isHTTPS ? 443 : 80);
        req.verifyTLS = [PCSettings sharedSettings].verifyTLS;
        req.headers = headers;
        req.body = bodyData;

        __weak PCComposerViewController *weakSelf = self;
        __weak PCHTTPRequest *weakReq = req;
        req.onComplete = ^(NSInteger status, NSData *respBody, NSError *error) {
            PCComposerViewController *strongSelf = weakSelf;
            PCHTTPRequest *strongReq = weakReq;
            if (!strongSelf) return;
            strongSelf.isSending = NO;

            PCRequestRecord *rec = [[PCRequestRecord alloc] init];
            rec.timestamp = start;
            rec.durationMs = (NSInteger)(([[NSDate date] timeIntervalSince1970] - start) * 1000.0);
            rec.appBundleId = @"com.ios6.pcapios";
            rec.appName = @"PCAPiOS Composer (mbedTLS)";
            rec.captureSource = @"Composer (mbedTLS 1.2)";
            rec.method = method;
            rec.url = urlStr;
            [rec populateURLComponents];
            rec.requestHeaders = headers;
            rec.requestBody = bodyData;
            rec.bytesSent = [bodyData length];
            rec.statusCode = status;
            rec.responseHeaders = strongReq.responseHeaders ?: [NSDictionary dictionary];
            rec.responseBody = respBody;
            rec.bytesReceived = [respBody length];
            rec.tlsVersion = strongReq.tlsVersion ?: (isHTTPS ? @"TLS 1.2 (mbedTLS)" : @"Plain HTTP");
            rec.tlsSNI = effectiveHost;
            rec.cipherSuite = strongReq.cipherSuite ?: @"";
            if (error) {
                rec.errorText = [error localizedDescription];
                strongSelf.statusLabel.text = [NSString stringWithFormat:@"%@: %@", L(@"filter_errors"), [error localizedDescription]];
            } else {
                strongSelf.statusLabel.text = [NSString stringWithFormat:@"HTTP %ld (%@, %ld ms)",
                                               (long)status, PCFormatBytes([respBody length]), (long)rec.durationMs];
            }

            [[PCCaptureStore sharedStore] addOrUpdateRecord:rec];
            PCRequestDetailViewController *detailVC = [[PCRequestDetailViewController alloc] initWithRecord:rec];
            [strongSelf.navigationController pushViewController:detailVC animated:YES];
        };
        [req start];
    } else {
        dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
            NSMutableURLRequest *nsReq = [NSMutableURLRequest requestWithURL:url
                                                                 cachePolicy:NSURLRequestReloadIgnoringLocalCacheData
                                                             timeoutInterval:20.0];
            [nsReq setHTTPMethod:method];
            for (NSString *k in [headers allKeys]) {
                [nsReq setValue:[headers objectForKey:k] forHTTPHeaderField:k];
            }
            if (bodyData) {
                [nsReq setHTTPBody:bodyData];
            }

            NSURLResponse *resp = nil;
            NSError *err = nil;
            NSData *respData = [NSURLConnection sendSynchronousRequest:nsReq returningResponse:&resp error:&err];
            NSInteger dur = (NSInteger)(([[NSDate date] timeIntervalSince1970] - start) * 1000.0);

            PCMain(^{
                self.isSending = NO;
                PCRequestRecord *rec = [[PCRequestRecord alloc] init];
                rec.timestamp = start;
                rec.durationMs = dur;
                rec.appBundleId = @"com.ios6.pcapios";
                rec.appName = @"PCAPiOS Composer (System OS)";
                rec.captureSource = @"Composer (System NSURLConnection)";
                rec.method = method;
                rec.url = urlStr;
                [rec populateURLComponents];
                rec.requestHeaders = headers;
                rec.requestBody = bodyData;
                rec.bytesSent = [bodyData length];
                if ([resp isKindOfClass:[NSHTTPURLResponse class]]) {
                    NSHTTPURLResponse *http = (NSHTTPURLResponse *)resp;
                    rec.statusCode = [http statusCode];
                    rec.responseHeaders = [http allHeaderFields] ?: [NSDictionary dictionary];
                }
                rec.responseBody = respData;
                rec.bytesReceived = [respData length];
                if (err) {
                    rec.errorText = [NSString stringWithFormat:@"[%ld] %@", (long)[err code], [err localizedDescription]];
                    self.statusLabel.text = rec.errorText;
                } else {
                    self.statusLabel.text = [NSString stringWithFormat:@"HTTP %ld (%@, %ld ms)",
                                             (long)rec.statusCode, PCFormatBytes([respData length]), (long)dur];
                }

                [[PCCaptureStore sharedStore] addOrUpdateRecord:rec];
                PCRequestDetailViewController *detailVC = [[PCRequestDetailViewController alloc] initWithRecord:rec];
                [self.navigationController pushViewController:detailVC animated:YES];
            });
        });
    }
}

@end
