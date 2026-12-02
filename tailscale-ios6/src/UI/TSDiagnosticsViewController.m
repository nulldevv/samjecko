#import "TSDiagnosticsViewController.h"
#import "TSTheme.h"
#import "TSCommon.h"
#import "TSDiagnostics.h"
#import "TSClient.h"
#pragma clang diagnostic ignored "-Wunguarded-availability"

@interface TSDiagnosticsViewController ()
@property (nonatomic, copy) NSString *targetHost;
@property (nonatomic) NSInteger currentMode;
@property (nonatomic, strong) UISegmentedControl *modeSegment;
@property (nonatomic, strong) UIView *headerView;
@property (nonatomic, strong) UITextField *hostField;
@property (nonatomic, strong) UITextField *portField;
@property (nonatomic, strong) UIButton *actionButton;
@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) UIImageView *qrImageView;
@property (nonatomic, strong) UITextView *configTextView;

@property (nonatomic, strong) NSMutableArray *pingResults;
@property (nonatomic, strong) NSString *pingSummary;
@property (nonatomic, strong) NSMutableArray *scanResults;
@property (nonatomic, strong) NSArray *derpRegions;
@property (nonatomic) BOOL isRunning;
@end

@implementation TSDiagnosticsViewController

- (instancetype)initWithInitialHost:(NSString *)host mode:(NSInteger)mode
{
    self = [super init];
    if (self) {
        _targetHost = host;
        _currentMode = mode;
        _pingResults = [NSMutableArray array];
        _scanResults = [NSMutableArray array];
        _derpRegions = [TSDERPRegion defaultRegions];
        self.title = L(@"Diagnostics");
    }
    return self;
}

- (instancetype)init
{
    return [self initWithInitialHost:nil mode:0];
}

- (void)viewDidLoad
{
    [super viewDidLoad];

    // Mode Segment in navigation bar or top
    NSArray *modes = @[L(@"Ping"), L(@"Ports"), L(@"DERP Map"), L(@"WireGuard")];
    _modeSegment = [[UISegmentedControl alloc] initWithItems:modes];
    _modeSegment.segmentedControlStyle = UISegmentedControlStyleBar;
    _modeSegment.selectedSegmentIndex = _currentMode;
    [_modeSegment addTarget:self action:@selector(modeChanged:) forControlEvents:UIControlEventValueChanged];
    self.navigationItem.titleView = _modeSegment;

    // Header Controls View
    _headerView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, self.view.bounds.size.width, 50)];
    _headerView.autoresizingMask = UIViewAutoresizingFlexibleWidth;

    _hostField = [[UITextField alloc] initWithFrame:CGRectMake(10, 8, self.view.bounds.size.width - 170, 34)];
    _hostField.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    _hostField.borderStyle = UITextBorderStyleRoundedRect;
    _hostField.placeholder = L(@"Host or 100.x.y.z");
    _hostField.font = [UIFont systemFontOfSize:14];
    _hostField.autocapitalizationType = UITextAutocapitalizationTypeNone;
    _hostField.autocorrectionType = UITextAutocorrectionTypeNo;
    _hostField.delegate = self;
    if (_targetHost.length) _hostField.text = _targetHost;
    else if ([TSClient sharedClient].cachedNodes.count > 0) {
        TSNode *first = [TSClient sharedClient].cachedNodes.firstObject;
        _hostField.text = first.primaryIPv4;
    } else {
        _hostField.text = @"derp1.tailscale.com";
    }
    [_headerView addSubview:_hostField];

    _portField = [[UITextField alloc] initWithFrame:CGRectMake(self.view.bounds.size.width - 155, 8, 55, 34)];
    _portField.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
    _portField.borderStyle = UITextBorderStyleRoundedRect;
    _portField.placeholder = @"443";
    _portField.text = @"443";
    _portField.keyboardType = UIKeyboardTypeNumberPad;
    _portField.font = [UIFont systemFontOfSize:14];
    _portField.delegate = self;
    [_headerView addSubview:_portField];

    _actionButton = [UIButton buttonWithType:UIButtonTypeRoundedRect];
    _actionButton.frame = CGRectMake(self.view.bounds.size.width - 92, 8, 82, 34);
    _actionButton.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
    [_actionButton setTitle:L(@"Start") forState:UIControlStateNormal];
    [_actionButton addTarget:self action:@selector(actionButtonTapped) forControlEvents:UIControlEventTouchUpInside];
    [_headerView addSubview:_actionButton];

    [self.view addSubview:_headerView];

    // Table View for Results
    CGFloat top = 50;
    _tableView = [[UITableView alloc] initWithFrame:CGRectMake(0, top, self.view.bounds.size.width, self.view.bounds.size.height - top) style:UITableViewStylePlain];
    _tableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _tableView.dataSource = self;
    _tableView.delegate = self;
    [self.view addSubview:_tableView];

    // QR Image View & text container for WireGuard mode
    _qrImageView = [[UIImageView alloc] initWithFrame:CGRectMake((self.view.bounds.size.width - 180)/2.0, top + 15, 180, 180)];
    _qrImageView.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin;
    _qrImageView.contentMode = UIViewContentModeScaleAspectFit;
    _qrImageView.hidden = YES;
    [self.view addSubview:_qrImageView];

    _configTextView = [[UITextView alloc] initWithFrame:CGRectMake(15, top + 205, self.view.bounds.size.width - 30, self.view.bounds.size.height - top - 215)];
    _configTextView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _configTextView.editable = NO;
    _configTextView.font = [UIFont fontWithName:@"Courier" size:12] ?: [UIFont systemFontOfSize:12];
    _configTextView.hidden = YES;
    [self.view addSubview:_configTextView];

    [self applyTheme];
    [self updateViewForMode];
}

- (void)applyTheme
{
    TSTheme *theme = [TSTheme shared];
    self.view.backgroundColor = [theme backgroundColor];
    self.tableView.backgroundColor = [theme tableBackgroundColor];
    self.tableView.separatorColor = [theme separatorColor];
    _headerView.backgroundColor = [theme backgroundColor];

    _configTextView.backgroundColor = [theme cellBackgroundColor];
    _configTextView.textColor = [theme primaryTextColor];

    TSModernStyleNavigationBar(self.navigationController.navigationBar);
    TSModernSetTableViewDark(self.tableView, theme.isDark);
    [self.tableView reloadData];
}

- (void)cancelActiveOperations
{
    if (self.isRunning) {
        [[TSDiagnostics shared] cancelPing];
        [[TSDiagnostics shared] cancelPortScan];
        [[TSDiagnostics shared] cancelDERPBenchmark];
        self.isRunning = NO;
    }
}

- (void)selectMode:(NSInteger)mode andStart:(BOOL)start
{
    [self view]; // ensure view loaded
    [self cancelActiveOperations];
    self.currentMode = mode;
    self.modeSegment.selectedSegmentIndex = mode;
    [self updateViewForMode];
    if (start && mode < 3) {
        [self actionButtonTapped];
    }
}

- (void)modeChanged:(UISegmentedControl *)sender
{
    [self cancelActiveOperations];
    self.currentMode = sender.selectedSegmentIndex;
    [self updateViewForMode];
}

- (void)updateViewForMode
{
    CGFloat w = self.view.bounds.size.width;
    if (self.currentMode == 0) { // Ping
        _headerView.hidden = NO;
        _hostField.hidden = NO;
        _portField.hidden = NO;
        _hostField.frame = CGRectMake(10, 8, w - 170, 34);
        _portField.frame = CGRectMake(w - 155, 8, 55, 34);
        _actionButton.frame = CGRectMake(w - 92, 8, 82, 34);
        _actionButton.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
        [_actionButton setTitle:(self.isRunning ? L(@"Stop") : L(@"Ping")) forState:UIControlStateNormal];
        _tableView.hidden = NO;
        _qrImageView.hidden = YES;
        _configTextView.hidden = YES;
    } else if (self.currentMode == 1) { // Port Scan
        _headerView.hidden = NO;
        _hostField.hidden = NO;
        _portField.hidden = YES;
        _hostField.frame = CGRectMake(10, 8, w - 105, 34);
        _actionButton.frame = CGRectMake(w - 92, 8, 82, 34);
        _actionButton.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
        [_actionButton setTitle:(self.isRunning ? L(@"Stop") : L(@"Scan")) forState:UIControlStateNormal];
        _tableView.hidden = NO;
        _qrImageView.hidden = YES;
        _configTextView.hidden = YES;
    } else if (self.currentMode == 2) { // DERP
        _headerView.hidden = NO;
        _portField.hidden = YES;
        _hostField.hidden = YES;
        _actionButton.frame = CGRectMake(15, 8, w - 30, 34);
        _actionButton.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        [_actionButton setTitle:(self.isRunning ? L(@"Stop") : L(@"Benchmark 17 DERP Relays")) forState:UIControlStateNormal];
        _tableView.hidden = NO;
        _qrImageView.hidden = YES;
        _configTextView.hidden = YES;
    } else if (self.currentMode == 3) { // WireGuard
        _headerView.hidden = YES;
        _tableView.hidden = YES;
        _qrImageView.frame = CGRectMake((w - 180)/2.0, 20, 180, 180);
        _configTextView.frame = CGRectMake(15, 215, w - 30, self.view.bounds.size.height - 230);
        _qrImageView.hidden = NO;
        _configTextView.hidden = NO;
        [self generateWireGuardProfile];
    }
    [self.tableView reloadData];
}

- (void)actionButtonTapped
{
    [self.view endEditing:YES];
    if (self.isRunning) {
        [self cancelActiveOperations];
        [self updateViewForMode];
        return;
    }

    NSString *host = self.hostField.text.length ? self.hostField.text : @"derp1.tailscale.com";
    if (self.currentMode == 0) { // Ping
        int port = [self.portField.text intValue];
        if (port <= 0) port = 443;
        [self.pingResults removeAllObjects];
        self.pingSummary = nil;
        self.isRunning = YES;
        [self updateViewForMode];

        __weak typeof(self) weakSelf = self;
        [[TSDiagnostics shared] pingHost:host port:port count:5 progress:^(NSInteger seq, NSInteger latencyMs, NSString *details) {
            __strong typeof(weakSelf) strongSelf = weakSelf;
            if (!strongSelf || strongSelf.currentMode != 0) return;
            [strongSelf.pingResults addObject:details];
            [strongSelf.tableView reloadData];
            NSInteger rows = [strongSelf.tableView numberOfRowsInSection:0];
            NSInteger targetRow = (NSInteger)strongSelf.pingResults.count - 1;
            if (targetRow >= 0 && targetRow < rows) {
                NSIndexPath *ip = [NSIndexPath indexPathForRow:targetRow inSection:0];
                [strongSelf.tableView scrollToRowAtIndexPath:ip atScrollPosition:UITableViewScrollPositionBottom animated:YES];
            }
        } summary:^(NSInteger sent, NSInteger received, NSInteger minMs, NSInteger avgMs, NSInteger maxMs) {
            __strong typeof(weakSelf) strongSelf = weakSelf;
            if (!strongSelf || strongSelf.currentMode != 0) return;
            strongSelf.isRunning = NO;
            NSInteger loss = (sent > 0) ? (100 - (received * 100 / sent)) : 0;
            strongSelf.pingSummary = [NSString stringWithFormat:L(@"%ld sent, %ld rcvd (%ld%% loss) • min/avg/max = %ld/%ld/%ld ms"),
                                      (long)sent, (long)received, (long)loss, (long)minMs, (long)avgMs, (long)maxMs];
            [strongSelf updateViewForMode];
        }];
    } else if (self.currentMode == 1) { // Port Scan
        [self.scanResults removeAllObjects];
        self.isRunning = YES;
        [self updateViewForMode];

        __weak typeof(self) weakSelf = self;
        [[TSDiagnostics shared] scanHost:host ports:nil onResult:^(NSInteger port, NSString *service, BOOL isOpen, NSInteger latencyMs) {
            __strong typeof(weakSelf) strongSelf = weakSelf;
            if (!strongSelf || strongSelf.currentMode != 1) return;
            NSDictionary *entry = @{
                @"port": @(port),
                @"service": service,
                @"isOpen": @(isOpen),
                @"latency": @(latencyMs)
            };
            [strongSelf.scanResults addObject:entry];
            [strongSelf.tableView reloadData];
        } onComplete:^(NSArray *openPorts) {
            __strong typeof(weakSelf) strongSelf = weakSelf;
            if (!strongSelf || strongSelf.currentMode != 1) return;
            strongSelf.isRunning = NO;
            [strongSelf updateViewForMode];
        }];
    } else if (self.currentMode == 2) { // DERP Benchmark
        self.isRunning = YES;
        [self updateViewForMode];

        __weak typeof(self) weakSelf = self;
        [[TSDiagnostics shared] benchmarkDERPRegions:self.derpRegions progress:^(TSDERPRegion *region, NSInteger index, NSInteger total) {
            __strong typeof(weakSelf) strongSelf = weakSelf;
            if (!strongSelf || strongSelf.currentMode != 2) return;
            [strongSelf.tableView reloadData];
        } completion:^(NSArray *rankedRegions) {
            __strong typeof(weakSelf) strongSelf = weakSelf;
            if (!strongSelf || strongSelf.currentMode != 2) return;
            strongSelf.isRunning = NO;
            strongSelf.derpRegions = rankedRegions;
            [strongSelf updateViewForMode];
        }];
    }
}

- (void)generateWireGuardProfile
{
    NSString *ip = self.hostField.text.length ? self.hostField.text : @"100.120.30.99";
    NSString *cfg = [TSDiagnostics generateWireGuardConfigWithClientIP:ip
                                                             clientKey:@"eK8w...b9A="
                                                             peerKey:@"ts-server-key-xyz..."
                                                              endpoint:@"derp4.tailscale.com:41641"
                                                            allowedIPs:@"100.64.0.0/10, 0.0.0.0/0"
                                                                   dns:@"100.100.100.100"];
    _configTextView.text = cfg;
    _qrImageView.image = [TSDiagnostics generateQRCodeImageForString:cfg pixelSize:180];
}

#pragma mark - Table View Data Source

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section
{
    if (self.currentMode == 0) return self.pingResults.count + (self.pingSummary ? 1 : 0);
    if (self.currentMode == 1) return self.scanResults.count;
    if (self.currentMode == 2) return self.derpRegions.count;
    return 0;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath
{
    static NSString *CellId = @"TSDiagCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:CellId];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:CellId];
    }
    TSTheme *theme = [TSTheme shared];
    cell.backgroundColor = [theme cellBackgroundColor];
    cell.textLabel.textColor = [theme primaryTextColor];
    cell.detailTextLabel.textColor = [theme secondaryTextColor];
    cell.imageView.image = nil;

    if (self.currentMode == 0) { // Ping
        if (indexPath.row < self.pingResults.count) {
            cell.textLabel.text = self.pingResults[indexPath.row];
            cell.textLabel.font = [UIFont fontWithName:@"Courier" size:12] ?: [UIFont systemFontOfSize:12];
            cell.detailTextLabel.text = nil;
        } else if (self.pingSummary) {
            cell.textLabel.text = self.pingSummary;
            cell.textLabel.font = [UIFont boldSystemFontOfSize:12];
            cell.detailTextLabel.text = nil;
        }
    } else if (self.currentMode == 1) { // Ports
        if (indexPath.row < self.scanResults.count) {
            NSDictionary *entry = self.scanResults[indexPath.row];
            cell.textLabel.text = [NSString stringWithFormat:@"Port %ld (%@)", (long)[entry[@"port"] integerValue], entry[@"service"]];
            cell.textLabel.font = [UIFont boldSystemFontOfSize:14];
            BOOL open = [entry[@"isOpen"] boolValue];
            NSInteger lat = [entry[@"latency"] integerValue];
            if (open) {
                cell.detailTextLabel.text = [NSString stringWithFormat:L(@"OPEN (%ld ms)"), (long)lat];
                cell.detailTextLabel.textColor = [theme onlineGreenColor];
            } else {
                cell.detailTextLabel.text = L(@"CLOSED");
                cell.detailTextLabel.textColor = [theme offlineGreyColor];
            }
        }
    } else if (self.currentMode == 2) { // DERP
        if (indexPath.row < self.derpRegions.count) {
            TSDERPRegion *r = self.derpRegions[indexPath.row];
            cell.textLabel.text = [NSString stringWithFormat:@"#%ld %@", (long)r.regionId, r.regionName];
            cell.textLabel.font = [UIFont boldSystemFontOfSize:14];
            if (r.isProbing) {
                cell.detailTextLabel.text = L(@"Probing…");
                cell.detailTextLabel.textColor = [theme accentColor];
            } else if (r.latencyMs > 0) {
                cell.detailTextLabel.text = [NSString stringWithFormat:@"%ld ms", (long)r.latencyMs];
                cell.detailTextLabel.textColor = (r.latencyMs < 50) ? [theme onlineGreenColor] : [theme secondaryTextColor];
            } else if (r.latencyMs == -1) {
                cell.detailTextLabel.text = @"-";
            } else {
                cell.detailTextLabel.text = L(@"Timeout");
                cell.detailTextLabel.textColor = [UIColor redColor];
            }
        }
    }
    return cell;
}

- (BOOL)textFieldShouldReturn:(UITextField *)textField
{
    [textField resignFirstResponder];
    [self actionButtonTapped];
    return YES;
}

@end
