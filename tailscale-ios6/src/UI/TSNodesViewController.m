#import "TSNodesViewController.h"
#import "TSTheme.h"
#import "TSCommon.h"
#import "TSClient.h"
#import "TSNode.h"
#import "TSNodeCell.h"
#import "TSNodeDetailViewController.h"
#import "TSLoginViewController.h"
#import "TSTunnelManager.h"
#pragma clang diagnostic ignored "-Wunguarded-availability"

@interface TSNodesViewController ()
@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) UIView *headerContainerView;
@property (nonatomic, strong) UIView *vpnCardView;
@property (nonatomic, strong) UILabel *vpnTitleLabel;
@property (nonatomic, strong) UILabel *vpnStatusLabel;
@property (nonatomic, strong) UILabel *vpnStatsLabel;
@property (nonatomic, strong) UISwitch *vpnSwitch;
@property (nonatomic, strong) UIActivityIndicatorView *vpnSpinner;

@property (nonatomic, strong) UISearchBar *searchBar;
@property (nonatomic, strong) UISegmentedControl *filterSegment;
@property (nonatomic, strong) UIRefreshControl *refreshControl;
@property (nonatomic, strong) UILabel *emptyLabel;
@property (nonatomic, strong) NSArray *allNodes;
@property (nonatomic, strong) NSArray *filteredNodes;
@property (nonatomic, copy) NSString *searchQuery;
@end

@implementation TSNodesViewController

- (void)viewDidLoad
{
    [super viewDidLoad];
    self.title = L(@"Machines");

    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemRefresh target:self action:@selector(refreshNodes)];

    // Filter Segmented Control in title bar
    NSArray *segments = @[L(@"All"), L(@"Online"), L(@"Exit Nodes"), L(@"Shared")];
    _filterSegment = [[UISegmentedControl alloc] initWithItems:segments];
    _filterSegment.segmentedControlStyle = UISegmentedControlStyleBar;
    _filterSegment.selectedSegmentIndex = 0;
    [_filterSegment addTarget:self action:@selector(filterChanged:) forControlEvents:UIControlEventValueChanged];
    self.navigationItem.titleView = _filterSegment;

    // Table View
    _tableView = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStylePlain];
    _tableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _tableView.dataSource = self;
    _tableView.delegate = self;
    _tableView.rowHeight = 64;
    [self.view addSubview:_tableView];

    // Header container (VPN Card + Search Bar)
    _headerContainerView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, self.view.bounds.size.width, 122)];
    _headerContainerView.autoresizingMask = UIViewAutoresizingFlexibleWidth;

    // VPN Connection Card (iOS 6 skeuomorphic banner)
    _vpnCardView = [[UIView alloc] initWithFrame:CGRectMake(10, 8, self.view.bounds.size.width - 20, 62)];
    _vpnCardView.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    _vpnCardView.layer.cornerRadius = 8.0;
    _vpnCardView.layer.borderWidth = 1.0;
    _vpnCardView.clipsToBounds = YES;
    [_headerContainerView addSubview:_vpnCardView];

    _vpnTitleLabel = [[UILabel alloc] initWithFrame:CGRectMake(12, 8, 160, 18)];
    _vpnTitleLabel.font = [UIFont boldSystemFontOfSize:15];
    _vpnTitleLabel.backgroundColor = [UIColor clearColor];
    _vpnTitleLabel.text = @"MeshNet VPN";
    [_vpnCardView addSubview:_vpnTitleLabel];

    _vpnStatusLabel = [[UILabel alloc] initWithFrame:CGRectMake(12, 26, self.view.bounds.size.width - 120, 16)];
    _vpnStatusLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    _vpnStatusLabel.font = [UIFont systemFontOfSize:12];
    _vpnStatusLabel.backgroundColor = [UIColor clearColor];
    _vpnStatusLabel.text = L(@"Disconnected");
    [_vpnCardView addSubview:_vpnStatusLabel];

    _vpnStatsLabel = [[UILabel alloc] initWithFrame:CGRectMake(12, 42, self.view.bounds.size.width - 120, 14)];
    _vpnStatsLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    _vpnStatsLabel.font = [UIFont fontWithName:@"Courier" size:10] ?: [UIFont systemFontOfSize:10];
    _vpnStatsLabel.backgroundColor = [UIColor clearColor];
    _vpnStatsLabel.text = @"";
    [_vpnCardView addSubview:_vpnStatsLabel];

    _vpnSwitch = [[UISwitch alloc] init];
    _vpnSwitch.frame = CGRectMake(_vpnCardView.bounds.size.width - 85, 16, 75, 27);
    _vpnSwitch.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
    [_vpnSwitch addTarget:self action:@selector(vpnSwitchToggled:) forControlEvents:UIControlEventValueChanged];
    [_vpnCardView addSubview:_vpnSwitch];

    _vpnSpinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleGray];
    _vpnSpinner.center = CGPointMake(_vpnCardView.bounds.size.width - 105, 30);
    _vpnSpinner.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
    _vpnSpinner.hidesWhenStopped = YES;
    [_vpnCardView addSubview:_vpnSpinner];

    // Search Bar
    _searchBar = [[UISearchBar alloc] initWithFrame:CGRectMake(0, 76, self.view.bounds.size.width, 44)];
    _searchBar.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    _searchBar.delegate = self;
    _searchBar.placeholder = L(@"Search machines, IPs, tags…");
    [_headerContainerView addSubview:_searchBar];

    _tableView.tableHeaderView = _headerContainerView;

    // Refresh control
    if ([UIRefreshControl class]) {
        _refreshControl = [[UIRefreshControl alloc] init];
        [_refreshControl addTarget:self action:@selector(refreshNodes) forControlEvents:UIControlEventValueChanged];
        [_tableView addSubview:_refreshControl];
    }

    // Empty state label
    _emptyLabel = [[UILabel alloc] initWithFrame:CGRectMake(20, 160, self.view.bounds.size.width - 40, 60)];
    _emptyLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    _emptyLabel.numberOfLines = 2;
    _emptyLabel.textAlignment = UITextAlignmentCenter;
    _emptyLabel.font = [UIFont systemFontOfSize:15];
    _emptyLabel.backgroundColor = [UIColor clearColor];
    _emptyLabel.hidden = YES;
    [_tableView addSubview:_emptyLabel];

    // Notifications
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(onNodesUpdated:) name:TSNodesDidUpdateNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(applyTheme) name:TSThemeDidChangeNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(onAccountChanged:) name:TSAccountDidChangeNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(onTunnelStateChanged:) name:TSTunnelStateDidChangeNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(onTunnelStatsUpdated:) name:TSTunnelStatsDidUpdateNotification object:nil];

    [self applyTheme];
    [self updateVPNCardUI];
    [self loadInitialData];
}

- (void)viewWillAppear:(BOOL)animated
{
    [super viewWillAppear:animated];
    [self updateVPNCardUI];
}

- (void)viewDidAppear:(BOOL)animated
{
    [super viewDidAppear:animated];
    if (![[TSAccount sharedAccount] isConfigured] && !self.presentedViewController) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [self showLoginScreenAnimated:YES];
        });
    }
}

- (void)applyTheme
{
    TSTheme *theme = [TSTheme shared];
    self.view.backgroundColor = [theme backgroundColor];
    self.tableView.backgroundColor = [theme tableBackgroundColor];
    self.tableView.separatorColor = [theme separatorColor];
    self.emptyLabel.textColor = [theme secondaryTextColor];

    _vpnCardView.backgroundColor = [theme cellBackgroundColor];
    _vpnCardView.layer.borderColor = [theme separatorColor].CGColor;
    _vpnTitleLabel.textColor = [theme primaryTextColor];

    TSModernStyleNavigationBar(self.navigationController.navigationBar);
    TSModernStyleSearchBar(self.searchBar);
    TSModernSetTableViewDark(self.tableView, theme.isDark);

    [self updateVPNCardUI];
    [self.tableView reloadData];
}

- (void)vpnSwitchToggled:(UISwitch *)sender
{
    TSTunnelManager *mgr = [TSTunnelManager shared];
    if (sender.isOn) {
        [_vpnSpinner startAnimating];
        [mgr connectWithCompletion:^(BOOL success, NSError *error) {
            [self.vpnSpinner stopAnimating];
            if (!success) {
                [self.vpnSwitch setOn:NO animated:YES];
                UIAlertView *alert = [[UIAlertView alloc] initWithTitle:L(@"VPN Connection Failed")
                                                               message:error.localizedDescription
                                                              delegate:nil
                                                     cancelButtonTitle:L(@"OK")
                                                     otherButtonTitles:nil];
                [alert show];
            }
        }];
    } else {
        [mgr disconnect];
    }
}

- (void)onTunnelStateChanged:(NSNotification *)note
{
    [self updateVPNCardUI];
}

- (void)onTunnelStatsUpdated:(NSNotification *)note
{
    TSTunnelManager *mgr = [TSTunnelManager shared];
    if (mgr.state == TSTunnelStateConnected) {
        _vpnStatsLabel.text = [NSString stringWithFormat:@"↓ %@  ↑ %@",
                               TSFormatBytes(mgr.bytesIn), TSFormatBytes(mgr.bytesOut)];
    }
}

- (void)updateVPNCardUI
{
    TSTheme *theme = [TSTheme shared];
    TSTunnelManager *mgr = [TSTunnelManager shared];

    if (mgr.state == TSTunnelStateConnected) {
        [_vpnSwitch setOn:YES animated:YES];
        [_vpnSpinner stopAnimating];
        _vpnStatusLabel.text = [NSString stringWithFormat:@"%@ • %@", mgr.statusMessage, mgr.assignedIP ?: @"100.x.y.z"];
        _vpnStatusLabel.textColor = [theme onlineGreenColor];
        _vpnStatsLabel.text = [NSString stringWithFormat:@"↓ %@  ↑ %@",
                               TSFormatBytes(mgr.bytesIn), TSFormatBytes(mgr.bytesOut)];
        _vpnStatsLabel.textColor = [theme secondaryTextColor];
    } else if (mgr.state == TSTunnelStateConnecting) {
        [_vpnSwitch setOn:YES animated:YES];
        [_vpnSpinner startAnimating];
        _vpnStatusLabel.text = mgr.statusMessage;
        _vpnStatusLabel.textColor = [theme accentColor];
        _vpnStatsLabel.text = @"";
    } else {
        [_vpnSwitch setOn:NO animated:YES];
        [_vpnSpinner stopAnimating];
        _vpnStatusLabel.text = mgr.statusMessage;
        _vpnStatusLabel.textColor = [theme secondaryTextColor];
        _vpnStatsLabel.text = @"";
    }
}

- (void)showLoginScreenAnimated:(BOOL)animated
{
    if (self.presentedViewController) return;
    TSLoginViewController *login = [[TSLoginViewController alloc] init];
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:login];
    if (TSIsPad()) {
        nav.modalPresentationStyle = UIModalPresentationFormSheet;
    }
    [self presentViewController:nav animated:animated completion:nil];
}

- (void)onAccountChanged:(NSNotification *)note
{
    [self refreshNodes];
}

- (void)loadInitialData
{
    TSClient *client = [TSClient sharedClient];
    if (client.cachedNodes.count > 0) {
        self.allNodes = client.cachedNodes;
        [self applyFilterAndReload];
    }
    [self refreshNodes];
}

- (void)refreshNodes
{
    if (![[TSAccount sharedAccount] isConfigured]) {
        [_refreshControl endRefreshing];
        return;
    }

    TSClient *client = [TSClient sharedClient];
    __weak typeof(self) weakSelf = self;
    [client fetchNodesWithCompletion:^(NSArray *nodes, NSError *error) {
        __strong typeof(weakSelf) strongSelf = weakSelf;
        [strongSelf.refreshControl endRefreshing];
        if (nodes) {
            strongSelf.allNodes = nodes;
            [strongSelf applyFilterAndReload];
        }
    }];
}

- (void)onNodesUpdated:(NSNotification *)note
{
    self.allNodes = [TSClient sharedClient].cachedNodes;
    [self applyFilterAndReload];
}

- (void)filterChanged:(UISegmentedControl *)sender
{
    [self applyFilterAndReload];
}

- (void)applyFilterAndReload
{
    NSInteger segment = self.filterSegment.selectedSegmentIndex;
    NSString *query = [self.searchQuery lowercaseString];

    NSMutableArray *filtered = [NSMutableArray array];
    for (TSNode *node in self.allNodes) {
        if (segment == 1 && !node.isOnline) continue;
        if (segment == 2 && !node.isExitNode && !node.isExitNodeOption) continue;
        if (segment == 3 && !node.isExternal) continue;

        if (query.length > 0) {
            BOOL matches = NO;
            if ([node.name.lowercaseString rangeOfString:query].location != NSNotFound) matches = YES;
            if ([node.hostname.lowercaseString rangeOfString:query].location != NSNotFound) matches = YES;
            if ([node.user.lowercaseString rangeOfString:query].location != NSNotFound) matches = YES;
            if (node.primaryIPv4 && [node.primaryIPv4 rangeOfString:query].location != NSNotFound) matches = YES;
            for (NSString *t in node.tags) {
                if ([t.lowercaseString rangeOfString:query].location != NSNotFound) matches = YES;
            }
            if (!matches) continue;
        }

        [filtered addObject:node];
    }

    self.filteredNodes = filtered;
    self.emptyLabel.hidden = (self.filteredNodes.count > 0);
    if (self.filteredNodes.count == 0) {
        self.emptyLabel.text = self.allNodes.count == 0 ?
            L(@"No machines found in Tailnet.\nPull to refresh or check API key.") :
            L(@"No machines match your search or filter.");
    }
    [self.tableView reloadData];
}

#pragma mark - Search Bar Delegate

- (void)searchBar:(UISearchBar *)searchBar textDidChange:(NSString *)searchText
{
    self.searchQuery = searchText;
    [self applyFilterAndReload];
}

- (void)searchBarSearchButtonClicked:(UISearchBar *)searchBar
{
    [searchBar resignFirstResponder];
}

- (void)searchBarCancelButtonClicked:(UISearchBar *)searchBar
{
    searchBar.text = @"";
    self.searchQuery = nil;
    [searchBar resignFirstResponder];
    [self applyFilterAndReload];
}

#pragma mark - Table View Data Source

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section
{
    return self.filteredNodes.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath
{
    static NSString *CellId = @"TSNodeCell";
    TSNodeCell *cell = [tableView dequeueReusableCellWithIdentifier:CellId];
    if (!cell) {
        cell = [[TSNodeCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:CellId];
    }
    if (indexPath.row < self.filteredNodes.count) {
        [cell configureWithNode:self.filteredNodes[indexPath.row]];
    }
    return cell;
}

#pragma mark - Table View Delegate

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath
{
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.row < self.filteredNodes.count) {
        TSNode *node = self.filteredNodes[indexPath.row];
        TSNodeDetailViewController *detail = [[TSNodeDetailViewController alloc] initWithNode:node];
        [self.navigationController pushViewController:detail animated:YES];
    }
}

- (void)activateDemoMode
{
    TSAccount *acc = [TSAccount sharedAccount];
    acc.accountType = TSAccountTypeDemo;
    acc.serverURL = @"https://api.tailscale.com";
    acc.tailnet = @"demo-tailnet";
    acc.apiKey = @"demo-key";
    [acc save];

    if (self.presentedViewController) {
        [self dismissViewControllerAnimated:NO completion:nil];
    }
    [self refreshNodes];
}

- (void)pushFirstNodeDetail
{
    if (self.filteredNodes.count > 0) {
        [self.navigationController popToRootViewControllerAnimated:NO];
        TSNode *node = self.filteredNodes[0];
        TSNodeDetailViewController *detail = [[TSNodeDetailViewController alloc] initWithNode:node];
        [self.navigationController pushViewController:detail animated:NO];
    }
}

@end
