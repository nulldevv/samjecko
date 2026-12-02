#import "PCFeedViewController.h"
#import "PCCommon.h"
#import "PCModern.h"
#import "PCTheme.h"
#import "PCCaptureStore.h"
#import "PCCaptureServer.h"
#import "PCSettings.h"
#import "PCRequestDetailViewController.h"
#import <QuartzCore/QuartzCore.h>

@interface PCRequestCell : UITableViewCell
@property (nonatomic, strong) UILabel *methodBadge;
@property (nonatomic, strong) UILabel *statusBadge;
@property (nonatomic, strong) UILabel *hostLabel;
@property (nonatomic, strong) UILabel *timeLabel;
@property (nonatomic, strong) UILabel *pathLabel;
@property (nonatomic, strong) UILabel *metaLabel;
@property (nonatomic, strong) UILabel *argsLabel;
- (void)configureWithRecord:(PCRequestRecord *)rec;
@end

@implementation PCRequestCell

- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuseIdentifier
{
    self = [super initWithStyle:style reuseIdentifier:reuseIdentifier];
    if (self) {
        self.accessoryType = UITableViewCellAccessoryDisclosureIndicator;

        _methodBadge = [[UILabel alloc] initWithFrame:CGRectMake(8, 6, 48, 17)];
        _methodBadge.font = [UIFont boldSystemFontOfSize:10.0f];
        _methodBadge.textColor = [UIColor whiteColor];
        _methodBadge.textAlignment = PCTextAlignmentCenter();
        _methodBadge.layer.cornerRadius = 3.5f;
        _methodBadge.layer.masksToBounds = YES;
        [self.contentView addSubview:_methodBadge];

        _statusBadge = [[UILabel alloc] initWithFrame:CGRectMake(60, 6, 38, 17)];
        _statusBadge.font = [UIFont boldSystemFontOfSize:10.0f];
        _statusBadge.textColor = [UIColor whiteColor];
        _statusBadge.textAlignment = PCTextAlignmentCenter();
        _statusBadge.layer.cornerRadius = 3.5f;
        _statusBadge.layer.masksToBounds = YES;
        [self.contentView addSubview:_statusBadge];

        _hostLabel = [[UILabel alloc] initWithFrame:CGRectMake(104, 5, 136, 18)];
        _hostLabel.font = [UIFont boldSystemFontOfSize:13.0f];
        _hostLabel.textColor = [UIColor colorWithRed:0.07f green:0.13f blue:0.24f alpha:1.0f];
        _hostLabel.backgroundColor = [UIColor clearColor];
        _hostLabel.lineBreakMode = PCLineBreakTail();
        [self.contentView addSubview:_hostLabel];

        _timeLabel = [[UILabel alloc] initWithFrame:CGRectMake(242, 6, 52, 16)];
        _timeLabel.font = [UIFont systemFontOfSize:10.0f];
        _timeLabel.textColor = [UIColor colorWithRed:0.45f green:0.50f blue:0.58f alpha:1.0f];
        _timeLabel.backgroundColor = [UIColor clearColor];
        _timeLabel.textAlignment = PCTextAlignmentRight();
        [self.contentView addSubview:_timeLabel];

        _pathLabel = [[UILabel alloc] initWithFrame:CGRectMake(8, 25, 170, 16)];
        _pathLabel.font = [UIFont boldSystemFontOfSize:11.5f];
        _pathLabel.textColor = [UIColor colorWithRed:0.14f green:0.32f blue:0.58f alpha:1.0f];
        _pathLabel.backgroundColor = [UIColor clearColor];
        _pathLabel.lineBreakMode = PCLineBreakMiddle();
        [self.contentView addSubview:_pathLabel];

        _metaLabel = [[UILabel alloc] initWithFrame:CGRectMake(180, 25, 114, 16)];
        _metaLabel.font = [UIFont systemFontOfSize:10.5f];
        _metaLabel.textColor = [UIColor colorWithRed:0.38f green:0.44f blue:0.52f alpha:1.0f];
        _metaLabel.backgroundColor = [UIColor clearColor];
        _metaLabel.textAlignment = PCTextAlignmentRight();
        _metaLabel.lineBreakMode = PCLineBreakHead();
        [self.contentView addSubview:_metaLabel];

        _argsLabel = [[UILabel alloc] initWithFrame:CGRectMake(8, 44, 286, 18)];
        _argsLabel.font = [UIFont fontWithName:@"Courier-Bold" size:10.5f] ?: [UIFont systemFontOfSize:10.5f];
        _argsLabel.textColor = [UIColor colorWithRed:0.12f green:0.28f blue:0.50f alpha:1.0f];
        _argsLabel.backgroundColor = [UIColor colorWithRed:0.91f green:0.94f blue:0.98f alpha:1.0f];
        _argsLabel.layer.cornerRadius = 3.0f;
        _argsLabel.layer.masksToBounds = YES;
        _argsLabel.lineBreakMode = PCLineBreakTail();
        [self.contentView addSubview:_argsLabel];
    }
    return self;
}

- (void)layoutSubviews
{
    [super layoutSubviews];
    CGFloat w = self.contentView.bounds.size.width;
    CGFloat timeW = 54.0f;
    _timeLabel.frame = CGRectMake(w - timeW - 4, 6, timeW, 16);
    _hostLabel.frame = CGRectMake(104, 5, MAX(60.0f, w - 104 - timeW - 8), 18);

    CGFloat metaW = MIN(150.0f, floorf(w * 0.44f));
    _pathLabel.frame = CGRectMake(8, 25, w - metaW - 16, 16);
    _metaLabel.frame = CGRectMake(w - metaW - 4, 25, metaW, 16);
    _argsLabel.frame = CGRectMake(8, 44, w - 12, 18);
}

- (void)configureWithRecord:(PCRequestRecord *)rec
{
    NSString *method = [rec.method length] ? [rec.method uppercaseString] : @"GET";
    _methodBadge.text = method;
    _methodBadge.backgroundColor = [PCTheme badgeColorForMethod:method];

    if ([rec.errorText length] > 0 && rec.statusCode == 0) {
        _statusBadge.text = @"ERR";
    } else if (rec.statusCode > 0) {
        _statusBadge.text = [NSString stringWithFormat:@"%ld", (long)rec.statusCode];
    } else if ([method isEqualToString:@"CONNECT"]) {
        _statusBadge.text = @"TLS";
    } else {
        _statusBadge.text = @"...";
    }
    _statusBadge.backgroundColor = [PCTheme badgeColorForStatus:rec.statusCode error:rec.errorText];

    _hostLabel.text = [rec.host length] ? rec.host : (rec.url ?: @"-");

    NSDateFormatter *df = [[NSDateFormatter alloc] init];
    [df setDateFormat:@"HH:mm:ss"];
    _timeLabel.text = [df stringFromDate:[NSDate dateWithTimeIntervalSince1970:rec.timestamp]] ?: @"";

    NSString *pathDisplay = [rec.path length] ? rec.path : @"/";
    if ([rec.queryString length] > 0) {
        pathDisplay = [NSString stringWithFormat:@"%@?%@", pathDisplay, rec.queryString];
    }
    _pathLabel.text = pathDisplay;

    NSString *appName = [rec.appName length] ? rec.appName : ([rec.appBundleId length] ? rec.appBundleId : @"App");
    _metaLabel.text = [NSString stringWithFormat:@"%@ • %ldms • %@",
                       appName,
                       (long)rec.durationMs,
                       PCFormatBytes(rec.bytesSent + rec.bytesReceived)];

    NSString *summary = [rec argumentsSummaryLine];
    if ([rec.errorText length] > 0) {
        _argsLabel.text = [NSString stringWithFormat:@" ! %@", rec.errorText];
        _argsLabel.textColor = [UIColor colorWithRed:0.74f green:0.12f blue:0.14f alpha:1.0f];
        _argsLabel.backgroundColor = [UIColor colorWithRed:0.99f green:0.91f blue:0.91f alpha:1.0f];
    } else if ([summary length] > 0) {
        _argsLabel.text = [NSString stringWithFormat:@" %@", summary];
        _argsLabel.textColor = [UIColor colorWithRed:0.10f green:0.26f blue:0.48f alpha:1.0f];
        _argsLabel.backgroundColor = [UIColor colorWithRed:0.91f green:0.94f blue:0.98f alpha:1.0f];
    } else if ([rec.tlsSNI length] > 0) {
        _argsLabel.text = [NSString stringWithFormat:@" SNI: %@ (%@)", rec.tlsSNI, rec.tlsVersion ?: @"TLS"];
        _argsLabel.textColor = [UIColor colorWithRed:0.16f green:0.38f blue:0.26f alpha:1.0f];
        _argsLabel.backgroundColor = [UIColor colorWithRed:0.91f green:0.97f blue:0.93f alpha:1.0f];
    } else {
        _argsLabel.text = [NSString stringWithFormat:@" %@", rec.url ?: @""];
        _argsLabel.textColor = [UIColor colorWithWhite:0.38f alpha:1.0f];
        _argsLabel.backgroundColor = [UIColor colorWithWhite:0.94f alpha:1.0f];
    }
}

@end

// ============================================================================
// PCFeedViewController
// ============================================================================

@interface PCFeedViewController () <UITableViewDataSource, UITableViewDelegate, UISearchBarDelegate>
@property (nonatomic, strong) UIView *statusBanner;
@property (nonatomic, strong) UIView *ledDot;
@property (nonatomic, strong) UILabel *statusTitleLabel;
@property (nonatomic, strong) UISearchBar *searchBar;
@property (nonatomic, strong) UISegmentedControl *filterSegment;
@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) UIView *emptyView;
@property (nonatomic, strong) NSArray *records;
@property (nonatomic, copy) NSString *activeAppFilter;
@end

@implementation PCFeedViewController

- (instancetype)init
{
    return [self initWithAppBundleId:nil hostFilter:nil];
}

- (instancetype)initWithAppBundleId:(NSString *)appBundleId hostFilter:(NSString *)hostFilter
{
    self = [super init];
    if (self) {
        _lockedAppBundleId = [appBundleId copy];
        _lockedHostFilter = [hostFilter copy];
        _activeAppFilter = [appBundleId copy];
        if ([hostFilter length] > 0) {
            self.title = hostFilter;
        } else if ([appBundleId length] > 0) {
            self.title = appBundleId;
        } else {
            self.title = L(@"app_title");
        }
        self.tabBarItem = [[UITabBarItem alloc] initWithTitle:L(@"tab_traffic")
                                                        image:[PCTheme tabIconTraffic]
                                                          tag:0];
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
    self.view.backgroundColor = [UIColor colorWithRed:0.93f green:0.95f blue:0.98f alpha:1.0f];

    [self updateNavigationButtons];

    CGFloat w = self.view.bounds.size.width;
    CGFloat h = self.view.bounds.size.height;

    // 1. Sleek Live Status Strip (26 pt)
    _statusBanner = [[UIView alloc] initWithFrame:CGRectMake(0, 0, w, 26)];
    _statusBanner.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    _statusBanner.backgroundColor = [PCTheme bannerBackground];

    _ledDot = [[UIView alloc] initWithFrame:CGRectMake(10, 8, 10, 10)];
    _ledDot.layer.cornerRadius = 5.0f;
    _ledDot.layer.masksToBounds = YES;
    [_statusBanner addSubview:_ledDot];

    _statusTitleLabel = [[UILabel alloc] initWithFrame:CGRectMake(26, 4, w - 34, 18)];
    _statusTitleLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    _statusTitleLabel.backgroundColor = [UIColor clearColor];
    _statusTitleLabel.font = [UIFont boldSystemFontOfSize:11.0f];
    _statusTitleLabel.textColor = [UIColor colorWithRed:0.88f green:0.94f blue:1.0f alpha:1.0f];
    [_statusBanner addSubview:_statusTitleLabel];

    [self.view addSubview:_statusBanner];

    // 2. Filter Segmented Control Bar (36 pt)
    UIView *segBar = [[UIView alloc] initWithFrame:CGRectMake(0, 26, w, 36)];
    segBar.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    segBar.backgroundColor = [UIColor colorWithRed:0.82f green:0.86f blue:0.91f alpha:1.0f];

    UIView *segBottomLine = [[UIView alloc] initWithFrame:CGRectMake(0, 35, w, 1)];
    segBottomLine.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    segBottomLine.backgroundColor = [UIColor colorWithRed:0.62f green:0.67f blue:0.74f alpha:1.0f];
    [segBar addSubview:segBottomLine];

    NSArray *segItems = [NSArray arrayWithObjects:
                         L(@"filter_all"),
                         L(@"filter_get"),
                         L(@"filter_post"),
                         L(@"filter_https"),
                         L(@"filter_errors"), nil];
    _filterSegment = [[UISegmentedControl alloc] initWithItems:segItems];
    _filterSegment.segmentedControlStyle = UISegmentedControlStyleBar;
    _filterSegment.tintColor = [UIColor colorWithRed:0.22f green:0.36f blue:0.56f alpha:1.0f];
    _filterSegment.frame = CGRectMake(8, 4, w - 16, 28);
    _filterSegment.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    _filterSegment.selectedSegmentIndex = 0;
    [_filterSegment addTarget:self action:@selector(filterChanged:) forControlEvents:UIControlEventValueChanged];
    [segBar addSubview:_filterSegment];
    [self.view addSubview:segBar];

    // 3. Table View with Search Bar in tableHeaderView
    _tableView = [[UITableView alloc] initWithFrame:CGRectMake(0, 62, w, h - 62) style:UITableViewStylePlain];
    _tableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _tableView.dataSource = self;
    _tableView.delegate = self;
    _tableView.rowHeight = 68.0f;

    _searchBar = [[UISearchBar alloc] initWithFrame:CGRectMake(0, 0, w, 44)];
    _searchBar.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    _searchBar.placeholder = L(@"search_placeholder");
    _searchBar.tintColor = [UIColor colorWithRed:0.22f green:0.36f blue:0.56f alpha:1.0f];
    _searchBar.delegate = self;
    if (PCModernIOS()) {
        PCModernStyleSearchBar(_searchBar);
    }
    _tableView.tableHeaderView = _searchBar;
    [self.view addSubview:_tableView];

    [PCEarlierUI attachRefreshControlToTableView:_tableView target:self action:@selector(pullToRefresh:)];

    // 4. Empty State View
    _emptyView = [[UIView alloc] initWithFrame:CGRectMake(0, 106, w, h - 106)];
    _emptyView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _emptyView.backgroundColor = [UIColor colorWithRed:0.93f green:0.95f blue:0.98f alpha:1.0f];

    UILabel *emptyTitle = [[UILabel alloc] initWithFrame:CGRectMake(16, 18, w - 32, 22)];
    emptyTitle.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    emptyTitle.backgroundColor = [UIColor clearColor];
    emptyTitle.textAlignment = PCTextAlignmentCenter();
    emptyTitle.font = [UIFont boldSystemFontOfSize:15.0f];
    emptyTitle.textColor = [UIColor colorWithRed:0.16f green:0.22f blue:0.34f alpha:1.0f];
    emptyTitle.text = L(@"empty_traffic_title");
    [_emptyView addSubview:emptyTitle];

    UILabel *emptyBody = [[UILabel alloc] initWithFrame:CGRectMake(20, 44, w - 40, 76)];
    emptyBody.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    emptyBody.backgroundColor = [UIColor clearColor];
    emptyBody.textAlignment = PCTextAlignmentCenter();
    emptyBody.numberOfLines = 0;
    emptyBody.font = [UIFont systemFontOfSize:12.5f];
    emptyBody.textColor = [UIColor colorWithRed:0.32f green:0.38f blue:0.48f alpha:1.0f];
    emptyBody.text = L(@"empty_traffic_body");
    [_emptyView addSubview:emptyBody];

    UIButton *sampleBtn = [RetroUIKit glossyButtonWithTitle:L(@"btn_load_sample")
                                                       tint:[PCTheme primaryBlue]
                                                     height:38.0f];
    sampleBtn.frame = CGRectMake((w - 250) / 2.0f, 128, 250, 38);
    sampleBtn.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin;
    [sampleBtn addTarget:self action:@selector(loadSampleTrafficTapped) forControlEvents:UIControlEventTouchUpInside];
    [_emptyView addSubview:sampleBtn];

    [self.view addSubview:_emptyView];

    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(reloadTraffic)
                                                 name:PCCaptureStoreDidChangeNotification
                                               object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(updateStatusBanner)
                                                 name:PCCaptureStateDidChangeNotification
                                               object:nil];

    [self reloadTraffic];
}

- (void)viewWillAppear:(BOOL)animated
{
    [super viewWillAppear:animated];
    [[PCCaptureStore sharedStore] ingestSpoolFile];
    [self reloadTraffic];
}

- (void)updateNavigationButtons
{
    if ([_lockedAppBundleId length] == 0 && [_lockedHostFilter length] == 0) {
        UIBarButtonItem *leftBtn = [[UIBarButtonItem alloc] initWithTitle:L(@"clear")
                                                                    style:UIBarButtonItemStyleBordered
                                                                   target:self
                                                                   action:@selector(leftMenuTapped)];
        self.navigationItem.leftBarButtonItem = leftBtn;
    }

    BOOL running = [PCCaptureServer sharedServer].isRunning;
    NSString *title = running ? L(@"capture_stop") : L(@"capture_start");
    UIBarButtonItem *rightBtn = [[UIBarButtonItem alloc] initWithTitle:title
                                                                 style:running ? UIBarButtonItemStyleDone : UIBarButtonItemStyleBordered
                                                                target:self
                                                                action:@selector(toggleCaptureTapped)];
    self.navigationItem.rightBarButtonItem = rightBtn;
}

- (void)updateStatusBanner
{
    [self updateNavigationButtons];

    BOOL running = [PCCaptureServer sharedServer].isRunning;
    _ledDot.backgroundColor = running
        ? [UIColor colorWithRed:0.18f green:0.86f blue:0.36f alpha:1.0f]
        : [UIColor colorWithRed:0.90f green:0.32f blue:0.28f alpha:1.0f];

    NSInteger proxyPort = [PCCaptureServer sharedServer].activeProxyPort;
    if (proxyPort <= 0) proxyPort = 8888;
    NSString *capState = running ? L(@"status_capturing_on") : L(@"status_capturing_off");

    NSUInteger shownCount = [_records count];
    long long totalBytes = [[PCCaptureStore sharedStore] totalBytesCaptured];
    if ([_activeAppFilter length] > 0) {
        _statusTitleLabel.text = [NSString stringWithFormat:@"%@  •  %@  •  %lu (%@)",
                                  capState, _activeAppFilter, (unsigned long)shownCount, PCFormatBytes(totalBytes)];
    } else {
        _statusTitleLabel.text = [NSString stringWithFormat:L(@"status_banner_fmt"),
                                  capState, (long)proxyPort, (unsigned long)shownCount, PCFormatBytes(totalBytes)];
    }
}

- (void)reloadTraffic
{
    NSString *appFilter = [_lockedAppBundleId length] ? _lockedAppBundleId : _activeAppFilter;
    PCMethodFilter mf = (PCMethodFilter)_filterSegment.selectedSegmentIndex;
    _records = [[PCCaptureStore sharedStore] recordsFilteredByQuery:_searchBar.text
                                                       methodFilter:mf
                                                        appBundleId:appFilter
                                                               host:_lockedHostFilter];
    [_tableView reloadData];
    _emptyView.hidden = ([_records count] > 0);
    [self updateStatusBanner];
}

- (void)pullToRefresh:(id)rc
{
    [[PCCaptureStore sharedStore] ingestSpoolFile];
    [self reloadTraffic];
    [PCEarlierUI endRefreshing:rc];
}

- (void)toggleCaptureTapped
{
    PCSettings *s = [PCSettings sharedSettings];
    if ([PCCaptureServer sharedServer].isRunning) {
        s.captureEnabled = NO;
        [s save];
        [[PCCaptureServer sharedServer] stopCapture];
    } else {
        s.captureEnabled = YES;
        [s save];
        [[PCCaptureServer sharedServer] startCapture];
    }
    [self updateStatusBanner];
}

- (void)leftMenuTapped
{
    NSArray *apps = [[PCCaptureStore sharedStore] appSummaries];
    NSMutableArray *titles = [NSMutableArray array];
    [titles addObject:L(@"show_all_apps")];
    for (NSDictionary *app in apps) {
        NSString *b = [app objectForKey:@"bundleId"] ?: @"";
        NSString *n = [app objectForKey:@"appName"] ?: b;
        [titles addObject:[NSString stringWithFormat:L(@"filter_app_fmt"), n, b]];
    }
    [titles addObject:L(@"btn_load_sample")];

    [RetroUIKit showActionSheetWithTitle:L(@"traffic_actions_title")
                                  inView:self.view
                       cancelButtonTitle:L(@"cancel")
                  destructiveButtonTitle:L(@"setting_clear_all")
                       otherButtonTitles:titles
                                 handler:^(NSInteger idx) {
        if (idx == 0) {
            [[PCCaptureStore sharedStore] clearAll];
            [self reloadTraffic];
        } else if (idx == 1) {
            _activeAppFilter = nil;
            [PCSettings sharedSettings].filterBundleId = @"";
            [[PCSettings sharedSettings] save];
            [self reloadTraffic];
        } else if (idx - 2 < (NSInteger)[apps count]) {
            NSDictionary *selected = [apps objectAtIndex:(idx - 2)];
            _activeAppFilter = [selected objectForKey:@"bundleId"];
            [self reloadTraffic];
        } else if (idx - 2 == (NSInteger)[apps count]) {
            [self loadSampleTrafficTapped];
        }
    }];
}

- (void)loadSampleTrafficTapped
{
    [[PCCaptureStore sharedStore] loadSampleTraffic];
    [self reloadTraffic];
}

- (void)filterChanged:(id)sender
{
    [self reloadTraffic];
}

// ============================================================================
// UISearchBarDelegate
// ============================================================================

- (void)searchBar:(UISearchBar *)searchBar textDidChange:(NSString *)searchText
{
    [self reloadTraffic];
}

- (void)searchBarTextDidBeginEditing:(UISearchBar *)searchBar
{
    [searchBar setShowsCancelButton:YES animated:YES];
}

- (void)searchBarTextDidEndEditing:(UISearchBar *)searchBar
{
    [searchBar setShowsCancelButton:NO animated:YES];
}

- (void)searchBarSearchButtonClicked:(UISearchBar *)searchBar
{
    [searchBar resignFirstResponder];
    [self reloadTraffic];
}

- (void)searchBarCancelButtonClicked:(UISearchBar *)searchBar
{
    searchBar.text = @"";
    [searchBar resignFirstResponder];
    [self reloadTraffic];
}

// ============================================================================
// UITableViewDataSource & UITableViewDelegate
// ============================================================================

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section
{
    return [_records count];
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath
{
    static NSString * const kReqCell = @"PCRequestCell";
    PCRequestCell *cell = (PCRequestCell *)[tableView dequeueReusableCellWithIdentifier:kReqCell];
    if (!cell) {
        cell = [[PCRequestCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:kReqCell];
    }
    if (indexPath.row < (NSInteger)[_records count]) {
        PCRequestRecord *rec = [_records objectAtIndex:indexPath.row];
        [cell configureWithRecord:rec];
    }
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath
{
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    [_searchBar resignFirstResponder];
    if (indexPath.row < (NSInteger)[_records count]) {
        PCRequestRecord *rec = [_records objectAtIndex:indexPath.row];
        PCRequestDetailViewController *vc = [[PCRequestDetailViewController alloc] initWithRecord:rec];
        [self.navigationController pushViewController:vc animated:YES];
    }
}

@end
