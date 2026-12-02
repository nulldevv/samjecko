#pragma clang diagnostic ignored "-Wunguarded-availability"
#import "TSLoginViewController.h"
#import "TSTheme.h"
#import "TSCommon.h"
#import "TSAccount.h"
#import "TSClient.h"

@interface TSLoginViewController ()
@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) UISegmentedControl *typeSegment;
@property (nonatomic, strong) UITextField *urlField;
@property (nonatomic, strong) UITextField *tailnetField;
@property (nonatomic, strong) UITextField *keyField;
@property (nonatomic, strong) UIButton *connectButton;
@property (nonatomic, strong) UIButton *demoButton;
@property (nonatomic, strong) UIActivityIndicatorView *spinner;
@end

@implementation TSLoginViewController

- (void)viewDidLoad
{
    [super viewDidLoad];
    self.title = L(@"Connect Tailscale");

    TSAccount *acc = [TSAccount sharedAccount];
    if ([acc isConfigured]) {
        self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemCancel target:self action:@selector(cancelTapped)];
    }

    _tableView = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStyleGrouped];
    _tableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _tableView.dataSource = self;
    _tableView.delegate = self;
    [self.view addSubview:_tableView];

    // Segmented control in header
    UIView *header = [[UIView alloc] initWithFrame:CGRectMake(0, 0, self.view.bounds.size.width, 140)];
    header.autoresizingMask = UIViewAutoresizingFlexibleWidth;

    // Header label
    UILabel *titleLbl = [[UILabel alloc] initWithFrame:CGRectMake(20, 15, self.view.bounds.size.width - 40, 44)];
    titleLbl.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    titleLbl.numberOfLines = 2;
    titleLbl.textAlignment = UITextAlignmentCenter;
    titleLbl.font = [UIFont systemFontOfSize:14];
    titleLbl.backgroundColor = [UIColor clearColor];
    titleLbl.text = L(@"Browse devices through the Tailscale or Headscale API. This build does not establish a VPN tunnel.");
    [header addSubview:titleLbl];

    NSArray *types = @[L(@"Tailscale"), L(@"Headscale"), L(@"Local Daemon")];
    _typeSegment = [[UISegmentedControl alloc] initWithItems:types];
    _typeSegment.segmentedControlStyle = UISegmentedControlStylePlain;
    _typeSegment.frame = CGRectMake(20, 75, self.view.bounds.size.width - 40, 40);
    _typeSegment.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    _typeSegment.selectedSegmentIndex = acc.accountType <= 2 ? acc.accountType : 0;
    [_typeSegment addTarget:self action:@selector(typeChanged:) forControlEvents:UIControlEventValueChanged];
    [header addSubview:_typeSegment];

    _tableView.tableHeaderView = header;

    // Footer with buttons
    UIView *footer = [[UIView alloc] initWithFrame:CGRectMake(0, 0, self.view.bounds.size.width, 140)];
    footer.autoresizingMask = UIViewAutoresizingFlexibleWidth;

    _connectButton = [UIButton buttonWithType:UIButtonTypeRoundedRect];
    _connectButton.frame = CGRectMake(20, 15, self.view.bounds.size.width - 40, 44);
    _connectButton.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    [_connectButton setTitle:L(@"Connect Tailnet") forState:UIControlStateNormal];
    _connectButton.titleLabel.font = [UIFont boldSystemFontOfSize:16];
    [_connectButton addTarget:self action:@selector(connectTapped) forControlEvents:UIControlEventTouchUpInside];
    [footer addSubview:_connectButton];

    _demoButton = [UIButton buttonWithType:UIButtonTypeRoundedRect];
    _demoButton.frame = CGRectMake(20, 70, self.view.bounds.size.width - 40, 40);
    _demoButton.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    [_demoButton setTitle:L(@"Explore Demo Tailnet (No Key Needed)") forState:UIControlStateNormal];
    [_demoButton addTarget:self action:@selector(demoTapped) forControlEvents:UIControlEventTouchUpInside];
    [footer addSubview:_demoButton];

    _spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleGray];
    _spinner.center = CGPointMake(self.view.bounds.size.width / 2.0, 125);
    _spinner.hidesWhenStopped = YES;
    [footer addSubview:_spinner];

    _tableView.tableFooterView = footer;

    // Fields
    _urlField = [[UITextField alloc] initWithFrame:CGRectMake(110, 10, self.view.bounds.size.width - 130, 24)];
    _urlField.autocapitalizationType = UITextAutocapitalizationTypeNone;
    _urlField.autocorrectionType = UITextAutocorrectionTypeNo;
    _urlField.font = [UIFont systemFontOfSize:14];
    _urlField.placeholder = @"https://headscale.myvpn.net";
    _urlField.text = (acc.accountType != TSAccountTypeTailscale) ? acc.serverURL : @"";
    _urlField.delegate = self;

    _tailnetField = [[UITextField alloc] initWithFrame:CGRectMake(110, 10, self.view.bounds.size.width - 130, 24)];
    _tailnetField.autocapitalizationType = UITextAutocapitalizationTypeNone;
    _tailnetField.autocorrectionType = UITextAutocorrectionTypeNo;
    _tailnetField.font = [UIFont systemFontOfSize:14];
    _tailnetField.placeholder = @"- (or user.github)";
    _tailnetField.text = acc.tailnet ?: @"-";
    _tailnetField.delegate = self;

    _keyField = [[UITextField alloc] initWithFrame:CGRectMake(110, 10, self.view.bounds.size.width - 130, 24)];
    _keyField.autocapitalizationType = UITextAutocapitalizationTypeNone;
    _keyField.autocorrectionType = UITextAutocorrectionTypeNo;
    _keyField.font = [UIFont systemFontOfSize:14];
    _keyField.placeholder = acc.accountType == TSAccountTypeHeadscale ? @"headscale api key" : @"tskey-api-…";
    _keyField.text = acc.apiKey ?: @"";
    _keyField.secureTextEntry = YES;
    _keyField.delegate = self;

    [self applyTheme];
}

- (void)applyTheme
{
    TSTheme *theme = [TSTheme shared];
    self.view.backgroundColor = [theme backgroundColor];
    self.tableView.backgroundColor = [theme tableBackgroundColor];
    self.tableView.separatorColor = [theme separatorColor];
    TSModernStyleNavigationBar(self.navigationController.navigationBar);
    TSModernSetTableViewDark(self.tableView, theme.isDark);
    [self.tableView reloadData];
}

- (void)cancelTapped
{
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (void)typeChanged:(UISegmentedControl *)sender
{
    if (sender.selectedSegmentIndex == 0) {
        _urlField.text = @"https://api.tailscale.com";
        _keyField.placeholder = @"tskey-api-…";
    } else if (sender.selectedSegmentIndex == 1) {
        _keyField.placeholder = @"headscale api key";
    } else {
        _urlField.text = @"http://127.0.0.1:41112";
        _keyField.placeholder = L(@"(optional)");
    }
    [self.tableView reloadData];
}

- (void)connectTapped
{
    [self.view endEditing:YES];
    [_spinner startAnimating];
    _connectButton.enabled = NO;

    TSAccount *acc = [TSAccount sharedAccount];
    acc.accountType = (TSAccountType)self.typeSegment.selectedSegmentIndex;
    if (acc.accountType == TSAccountTypeTailscale) {
        acc.serverURL = @"https://api.tailscale.com";
    } else {
        acc.serverURL = self.urlField.text.length ? self.urlField.text : @"https://api.tailscale.com";
    }
    acc.tailnet = self.tailnetField.text.length ? self.tailnetField.text : @"-";
    acc.apiKey = [self.keyField.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    [acc save];

    __weak typeof(self) weakSelf = self;
    [[TSClient sharedClient] fetchNodesWithCompletion:^(NSArray *nodes, NSError *error) {
        __strong typeof(weakSelf) strongSelf = weakSelf;
        [strongSelf.spinner stopAnimating];
        strongSelf.connectButton.enabled = YES;

        if (error) {
            UIAlertView *alert = [[UIAlertView alloc] initWithTitle:L(@"Connection Failed")
                                                           message:error.localizedDescription
                                                          delegate:nil
                                                 cancelButtonTitle:L(@"OK")
                                                 otherButtonTitles:nil];
            [alert show];
        } else {
            [strongSelf dismissViewControllerAnimated:YES completion:nil];
        }
    }];
}

- (void)demoTapped
{
    [self.view endEditing:YES];
    TSAccount *acc = [TSAccount sharedAccount];
    acc.accountType = TSAccountTypeDemo;
    acc.serverURL = @"https://api.tailscale.com";
    acc.tailnet = @"demo-tailnet";
    acc.apiKey = @"demo-key";
    [acc save];

    [[TSClient sharedClient] fetchNodesWithCompletion:^(NSArray *nodes, NSError *error) {
        [self dismissViewControllerAnimated:YES completion:nil];
    }];
}

#pragma mark - Table View Data Source

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section
{
    if (self.typeSegment.selectedSegmentIndex == TSAccountTypeHeadscale) {
        return L(@"Use an API key created with 'headscale apikeys create', not a preauth key. Enter the server's base URL, without /api/v1. This connects device management only, not a VPN tunnel.");
    }
    return L(@"This connection loads device information only. Private addresses require a working VPN connection provided separately.");
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView
{
    return 1;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section
{
    if (self.typeSegment.selectedSegmentIndex == 0) return 2; // Tailnet, API Key
    if (self.typeSegment.selectedSegmentIndex == 1) return 2; // Server URL, API Key
    return 1; // Server URL
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath
{
    static NSString *CellId = @"TSLoginCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:CellId];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:CellId];
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
    }
    TSTheme *theme = [TSTheme shared];
    cell.backgroundColor = [theme cellBackgroundColor];
    cell.textLabel.textColor = [theme primaryTextColor];

    // Remove existing subviews except textLabel
    for (UIView *v in cell.contentView.subviews) {
        if (v == self.urlField || v == self.tailnetField || v == self.keyField) {
            [v removeFromSuperview];
        }
    }

    if (self.typeSegment.selectedSegmentIndex == 0) { // Tailscale
        if (indexPath.row == 0) {
            cell.textLabel.text = L(@"Tailnet");
            [cell.contentView addSubview:self.tailnetField];
        } else {
            cell.textLabel.text = L(@"API Key");
            [cell.contentView addSubview:self.keyField];
        }
    } else if (self.typeSegment.selectedSegmentIndex == 1) { // Headscale
        if (indexPath.row == 0) {
            cell.textLabel.text = L(@"URL");
            [cell.contentView addSubview:self.urlField];
        } else {
            cell.textLabel.text = L(@"API Key");
            [cell.contentView addSubview:self.keyField];
        }
    } else { // Local Daemon
        cell.textLabel.text = L(@"URL");
        [cell.contentView addSubview:self.urlField];
    }

    return cell;
}

- (BOOL)textFieldShouldReturn:(UITextField *)textField
{
    [textField resignFirstResponder];
    return YES;
}

@end
