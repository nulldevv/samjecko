#import "OGLoginViewController.h"
#import "OGGoogleAuthViewController.h"
#import "OGSettingsViewController.h"
#import "OGTheme.h"
#import "OGCommon.h"
#import "OGAuth.h"
#import "OGClient.h"
#import "TNSettings.h"
#import "TNUtils.h"
#import <QuartzCore/QuartzCore.h>

@interface OGLoginViewController () <UITextFieldDelegate>
@property (nonatomic, strong) UIScrollView *scrollView;
@property (nonatomic, strong) UITextField *emailField;
@property (nonatomic, strong) UITextField *passwordField;
@property (nonatomic, strong) UITextField *captchaField;
@property (nonatomic, strong) UITextField *importSessionField;
@property (nonatomic, strong) UITextField *importAuthTokenField;
@property (nonatomic, strong) UIView *importCard;
@property (nonatomic, strong) UILabel *statusLabel;
@property (nonatomic, strong) UIActivityIndicatorView *spinner;
@property (nonatomic) BOOL showImportCard;
@end

@implementation OGLoginViewController

- (void)dealloc
{
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)viewDidLoad
{
    [super viewDidLoad];
    self.title = L(@"OGrind");
    self.view.backgroundColor = [OGTheme obsidianBg];
    if ([self respondsToSelector:@selector(setEdgesForExtendedLayout:)]) {
        [self setValue:@(0) forKey:@"edgesForExtendedLayout"];
    }

    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:L(@"Network")
                                                                              style:UIBarButtonItemStylePlain
                                                                             target:self
                                                                             action:@selector(onOpenSettings)];

    self.scrollView = [[UIScrollView alloc] initWithFrame:self.view.bounds];
    self.scrollView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [self.view addSubview:self.scrollView];

    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(dismissKeyboard)];
    tap.cancelsTouchesInView = NO;
    [self.scrollView addGestureRecognizer:tap];

    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(onKeyboardWillShow:) name:UIKeyboardWillShowNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(onKeyboardWillHide:) name:UIKeyboardWillHideNotification object:nil];

    [self buildContent];
}

- (void)dismissKeyboard
{
    [self.view endEditing:YES];
}

- (void)onKeyboardWillShow:(NSNotification *)n
{
    NSDictionary *info = n.userInfo;
    CGRect kb = [[info objectForKey:UIKeyboardFrameEndUserInfoKey] CGRectValue];
    kb = [self.view convertRect:kb fromView:nil];
    self.scrollView.contentInset = UIEdgeInsetsMake(0, 0, kb.size.height + 12, 0);
    self.scrollView.scrollIndicatorInsets = self.scrollView.contentInset;
}

- (void)onKeyboardWillHide:(NSNotification *)n
{
    self.scrollView.contentInset = UIEdgeInsetsZero;
    self.scrollView.scrollIndicatorInsets = UIEdgeInsetsZero;
}

// Original trademark-free geometric 3x3 obsidian+gold emblem
- (UIView *)buildLogoBadge
{
    UIView *badge = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 68, 68)];
    badge.backgroundColor = [OGTheme cardBg];
    badge.layer.cornerRadius = 15.0f;
    badge.layer.borderColor = [OGTheme gold].CGColor;
    badge.layer.borderWidth = 1.5f;
    badge.layer.shadowColor = [UIColor blackColor].CGColor;
    badge.layer.shadowOpacity = 0.6f;
    badge.layer.shadowOffset = CGSizeMake(0, 3);
    badge.layer.shadowRadius = 4.0f;

    CGFloat cell = 13.0f, gap = 4.0f, start = 10.5f;
    for (int r = 0; r < 3; r++) {
        for (int c = 0; c < 3; c++) {
            UIView *sq = [[UIView alloc] initWithFrame:CGRectMake(start + c * (cell + gap), start + r * (cell + gap), cell, cell)];
            BOOL highlight = (r == 1 && c == 1) || (r == 0 && c == 2) || (r == 2 && c == 0);
            sq.backgroundColor = highlight ? [OGTheme gold] : [UIColor colorWithWhite:1.0f alpha:0.16f];
            sq.layer.cornerRadius = 3.0f;
            [badge addSubview:sq];
        }
    }
    return badge;
}

- (UITextField *)makeFieldWithPlaceholder:(NSString *)ph frame:(CGRect)frame secure:(BOOL)secure keyboard:(UIKeyboardType)kb
{
    UITextField *tf = [[UITextField alloc] initWithFrame:frame];
    tf.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    tf.backgroundColor = [OGTheme obsidianBg];
    tf.textColor = [OGTheme textPrimary];
    tf.font = [UIFont systemFontOfSize:14.0f];
    tf.borderStyle = UITextBorderStyleRoundedRect;
    tf.layer.borderColor = [OGTheme hairline].CGColor;
    tf.layer.borderWidth = 1.0f;
    tf.layer.cornerRadius = 6.0f;
    tf.autocorrectionType = UITextAutocorrectionTypeNo;
    tf.autocapitalizationType = UITextAutocapitalizationTypeNone;
    tf.clearButtonMode = UITextFieldViewModeWhileEditing;
    tf.secureTextEntry = secure;
    tf.keyboardType = kb;
    tf.placeholder = ph;
    tf.delegate = self;
    return tf;
}

- (void)buildContent
{
    CGFloat w = self.view.bounds.size.width;
    CGFloat pad = 16.0f;
    CGFloat contentW = MIN(420.0f, w - pad * 2.0f);
    CGFloat x = (w - contentW) * 0.5f;
    CGFloat y = 18.0f;

    UIView *badge = [self buildLogoBadge];
    badge.center = CGPointMake(w * 0.5f, y + 34.0f);
    badge.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin;
    [self.scrollView addSubview:badge];
    y += 78.0f;

    UILabel *titleLbl = [[UILabel alloc] initWithFrame:CGRectMake(x, y, contentW, 28)];
    titleLbl.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin | UIViewAutoresizingFlexibleWidth;
    titleLbl.backgroundColor = [UIColor clearColor];
    [OGTheme setAlignment:UITextAlignmentCenter onLabel:titleLbl];
    titleLbl.font = [UIFont boldSystemFontOfSize:22.0f];
    titleLbl.textColor = [OGTheme gold];
    titleLbl.shadowColor = [UIColor blackColor];
    titleLbl.shadowOffset = CGSizeMake(0, 1);
    titleLbl.text = @"OGrind";
    [self.scrollView addSubview:titleLbl];
    y += 28.0f;

    UILabel *subLbl = [[UILabel alloc] initWithFrame:CGRectMake(x, y, contentW, 20)];
    subLbl.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin | UIViewAutoresizingFlexibleWidth;
    subLbl.backgroundColor = [UIColor clearColor];
    [OGTheme setAlignment:UITextAlignmentCenter onLabel:subLbl];
    subLbl.font = [UIFont systemFontOfSize:12.0f];
    subLbl.textColor = [OGTheme textSecondary];
    subLbl.text = L(@"Independent Open-Source Client • TLS 1.3");
    [self.scrollView addSubview:subLbl];
    y += 30.0f;

    // Primary Google Sign-In button
    UIButton *googleBtn = [UIButton buttonWithType:UIButtonTypeCustom];
    googleBtn.frame = CGRectMake(x, y, contentW, 44);
    googleBtn.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin | UIViewAutoresizingFlexibleWidth;
    [OGTheme styleGoldButton:googleBtn];
    [googleBtn setTitle:L(@"Sign in with Google") forState:UIControlStateNormal];
    [googleBtn addTarget:self action:@selector(onGoogleSignIn) forControlEvents:UIControlEventTouchUpInside];
    [self.scrollView addSubview:googleBtn];
    y += 54.0f;

    // Email + Password Card
    UIView *emailCard = [[UIView alloc] initWithFrame:CGRectMake(x, y, contentW, 194)];
    emailCard.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin | UIViewAutoresizingFlexibleWidth;
    emailCard.backgroundColor = [OGTheme cardBg];
    emailCard.layer.cornerRadius = 10.0f;
    emailCard.layer.borderColor = [OGTheme hairline].CGColor;
    emailCard.layer.borderWidth = 1.0f;
    [self.scrollView addSubview:emailCard];

    UILabel *cardTitle = [[UILabel alloc] initWithFrame:CGRectMake(12, 10, contentW - 24, 18)];
    cardTitle.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    cardTitle.backgroundColor = [UIColor clearColor];
    cardTitle.font = [UIFont boldSystemFontOfSize:12.0f];
    cardTitle.textColor = [OGTheme goldLight];
    cardTitle.text = L(@"EMAIL ACCOUNT LOGIN");
    [emailCard addSubview:cardTitle];

    self.emailField = [self makeFieldWithPlaceholder:L(@"Email") frame:CGRectMake(12, 34, contentW - 24, 34) secure:NO keyboard:UIKeyboardTypeEmailAddress];
    [emailCard addSubview:self.emailField];

    self.passwordField = [self makeFieldWithPlaceholder:L(@"Password") frame:CGRectMake(12, 74, contentW - 24, 34) secure:YES keyboard:UIKeyboardTypeDefault];
    [emailCard addSubview:self.passwordField];

    self.captchaField = [self makeFieldWithPlaceholder:L(@"Optional Captcha Token (if required)") frame:CGRectMake(12, 114, contentW - 24, 30) secure:NO keyboard:UIKeyboardTypeDefault];
    self.captchaField.font = [UIFont systemFontOfSize:12.0f];
    [emailCard addSubview:self.captchaField];

    UIButton *loginBtn = [UIButton buttonWithType:UIButtonTypeCustom];
    loginBtn.frame = CGRectMake(12, 150, (contentW - 24) * 0.62f, 36);
    loginBtn.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleRightMargin;
    [OGTheme styleDarkButton:loginBtn];
    [loginBtn setTitle:L(@"Sign in with Email") forState:UIControlStateNormal];
    [loginBtn addTarget:self action:@selector(onEmailSignIn) forControlEvents:UIControlEventTouchUpInside];
    [emailCard addSubview:loginBtn];

    UIButton *forgotBtn = [UIButton buttonWithType:UIButtonTypeCustom];
    forgotBtn.frame = CGRectMake(12 + (contentW - 24) * 0.62f + 6, 150, (contentW - 24) * 0.38f - 6, 36);
    forgotBtn.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleLeftMargin;
    [OGTheme styleDarkButton:forgotBtn];
    forgotBtn.titleLabel.font = [UIFont systemFontOfSize:12.0f];
    [forgotBtn setTitle:L(@"Forgot?") forState:UIControlStateNormal];
    [forgotBtn addTarget:self action:@selector(onForgotPassword) forControlEvents:UIControlEventTouchUpInside];
    [emailCard addSubview:forgotBtn];
    y += 206.0f;

    // Secondary actions row
    UIButton *importToggle = [UIButton buttonWithType:UIButtonTypeCustom];
    importToggle.frame = CGRectMake(x, y, (contentW - 8) * 0.5f, 38);
    importToggle.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin | UIViewAutoresizingFlexibleWidth;
    [OGTheme styleDarkButton:importToggle];
    [importToggle setTitle:L(@"Import Token / JWT") forState:UIControlStateNormal];
    [importToggle addTarget:self action:@selector(onToggleImport) forControlEvents:UIControlEventTouchUpInside];
    [self.scrollView addSubview:importToggle];

    UIButton *demoBtn = [UIButton buttonWithType:UIButtonTypeCustom];
    demoBtn.frame = CGRectMake(x + (contentW - 8) * 0.5f + 8, y, (contentW - 8) * 0.5f, 38);
    demoBtn.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin | UIViewAutoresizingFlexibleWidth;
    [OGTheme styleDarkButton:demoBtn];
    [demoBtn setTitle:L(@"Preview Demo Mode") forState:UIControlStateNormal];
    [demoBtn addTarget:self action:@selector(onDemoMode) forControlEvents:UIControlEventTouchUpInside];
    [self.scrollView addSubview:demoBtn];
    y += 48.0f;

    // Collapsible Direct Session / Token Import Card
    self.importCard = [[UIView alloc] initWithFrame:CGRectMake(x, y, contentW, 138)];
    self.importCard.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin | UIViewAutoresizingFlexibleWidth;
    self.importCard.backgroundColor = [OGTheme cardBg];
    self.importCard.layer.cornerRadius = 10.0f;
    self.importCard.layer.borderColor = [OGTheme hairline].CGColor;
    self.importCard.layer.borderWidth = 1.0f;
    self.importCard.hidden = YES;
    [self.scrollView addSubview:self.importCard];

    self.importSessionField = [self makeFieldWithPlaceholder:L(@"Session JWT (eyJ...)") frame:CGRectMake(12, 12, contentW - 24, 34) secure:NO keyboard:UIKeyboardTypeDefault];
    [self.importCard addSubview:self.importSessionField];

    self.importAuthTokenField = [self makeFieldWithPlaceholder:L(@"Optional authToken (refresh token)") frame:CGRectMake(12, 52, contentW - 24, 34) secure:NO keyboard:UIKeyboardTypeDefault];
    [self.importCard addSubview:self.importAuthTokenField];

    UIButton *doImportBtn = [UIButton buttonWithType:UIButtonTypeCustom];
    doImportBtn.frame = CGRectMake(12, 94, contentW - 24, 36);
    doImportBtn.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    [OGTheme styleGoldButton:doImportBtn];
    [doImportBtn setTitle:L(@"Activate Imported Session") forState:UIControlStateNormal];
    [doImportBtn addTarget:self action:@selector(onActivateImport) forControlEvents:UIControlEventTouchUpInside];
    [self.importCard addSubview:doImportBtn];

    // Status + Spinner
    self.spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleWhite];
    self.spinner.center = CGPointMake(w * 0.5f, y + 18);
    self.spinner.hidesWhenStopped = YES;
    [self.scrollView addSubview:self.spinner];

    self.statusLabel = [[UILabel alloc] initWithFrame:CGRectMake(x, y + 32, contentW, 44)];
    self.statusLabel.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin | UIViewAutoresizingFlexibleWidth;
    self.statusLabel.backgroundColor = [UIColor clearColor];
    [OGTheme setAlignment:UITextAlignmentCenter onLabel:self.statusLabel];
    self.statusLabel.font = [UIFont systemFontOfSize:12.0f];
    self.statusLabel.textColor = [OGTheme textSecondary];
    self.statusLabel.numberOfLines = 0;
    [self.scrollView addSubview:self.statusLabel];

    self.scrollView.contentSize = CGSizeMake(w, y + 90.0f);
}

- (void)onOpenSettings
{
    OGSettingsViewController *vc = [[OGSettingsViewController alloc] initWithStyle:UITableViewStyleGrouped];
    vc.preLoginMode = YES;
    [self.navigationController pushViewController:vc animated:YES];
}

- (void)onGoogleSignIn
{
    [self.view endEditing:YES];
    OGGoogleAuthViewController *vc = [[OGGoogleAuthViewController alloc] init];
    vc.initialMode = 0;
    [self.navigationController pushViewController:vc animated:YES];
}

- (void)onEmailSignIn
{
    [self.view endEditing:YES];
    [self.spinner startAnimating];
    self.statusLabel.text = L(@"Signing in via TLS 1.3...");
    [[OGAuth shared] loginWithEmail:self.emailField.text
                           password:self.passwordField.text
                       captchaToken:self.captchaField.text
                         completion:^(NSError *error) {
                             [self.spinner stopAnimating];
                             if (error) {
                                 self.statusLabel.text = error.localizedDescription;
                                 [TNUtils alertWithTitle:L(@"Sign-In Failed") message:error.localizedDescription];
                             }
                         }];
}

- (void)onToggleImport
{
    self.showImportCard = !self.showImportCard;
    self.importCard.hidden = !self.showImportCard;
    CGFloat extra = self.showImportCard ? 150.0f : 0.0f;
    CGFloat baseY = CGRectGetMinY(self.importCard.frame);
    self.spinner.center = CGPointMake(self.view.bounds.size.width * 0.5f, baseY + extra + 18.0f);
    CGRect sf = self.statusLabel.frame;
    sf.origin.y = baseY + extra + 32.0f;
    self.statusLabel.frame = sf;
    self.scrollView.contentSize = CGSizeMake(self.view.bounds.size.width, sf.origin.y + 60.0f);
}

- (void)onActivateImport
{
    [self.view endEditing:YES];
    [self.spinner startAnimating];
    [[OGAuth shared] importSessionWithSessionId:self.importSessionField.text
                                      authToken:self.importAuthTokenField.text
                                      profileId:nil
                               thirdPartyUserId:nil
                                    sessionKind:OGSessionKindGoogle
                                     completion:^(NSError *error) {
                                         [self.spinner stopAnimating];
                                         if (error) {
                                             [TNUtils alertWithTitle:L(@"Import Failed") message:error.localizedDescription];
                                         }
                                     }];
}

- (void)onDemoMode
{
    [[OGAuth shared] enableDemoMode];
}

- (void)onForgotPassword
{
    [TNUtils alertWithTitle:L(@"Password Reset")
                    message:L(@"Password reset is managed on the web portal or official mobile app. Once reset, return here or use Google Sign-In.")];
}

- (BOOL)textFieldShouldReturn:(UITextField *)textField
{
    if (textField == self.emailField) [self.passwordField becomeFirstResponder];
    else [textField resignFirstResponder];
    return YES;
}

@end
