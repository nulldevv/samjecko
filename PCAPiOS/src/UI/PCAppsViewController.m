#import "PCAppsViewController.h"
#import "PCCommon.h"
#import "PCTheme.h"
#import "PCCaptureStore.h"
#import "PCSettings.h"
#import "PCFeedViewController.h"

typedef NS_ENUM(NSInteger, PCAppsMode) {
    PCAppsModeByApp     = 0,
    PCAppsModeByHost    = 1,
    PCAppsModeRewrites  = 2,
};

@interface PCAppsViewController () <UITableViewDataSource, UITableViewDelegate>
@property (nonatomic, strong) UISegmentedControl *modeSegment;
@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) NSArray *appItems;
@property (nonatomic, strong) NSArray *hostItems;
@property (nonatomic, strong) NSArray *rewriteKeys;
@end

@implementation PCAppsViewController

- (instancetype)init
{
    self = [super init];
    if (self) {
        self.title = L(@"apps_title");
        self.tabBarItem = [[UITabBarItem alloc] initWithTitle:L(@"tab_apps")
                                                        image:[PCTheme tabIconApps]
                                                          tag:1];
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

    UIBarButtonItem *addBtn = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemAdd
                                                                            target:self
                                                                            action:@selector(addRewriteRuleTapped)];
    self.navigationItem.rightBarButtonItem = addBtn;

    CGFloat w = self.view.bounds.size.width;
    CGFloat h = self.view.bounds.size.height;

    UIView *topBar = [[UIView alloc] initWithFrame:CGRectMake(0, 0, w, 40)];
    topBar.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    topBar.backgroundColor = [UIColor colorWithRed:0.82f green:0.86f blue:0.91f alpha:1.0f];

    UIView *bottomLine = [[UIView alloc] initWithFrame:CGRectMake(0, 39, w, 1)];
    bottomLine.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    bottomLine.backgroundColor = [UIColor colorWithRed:0.62f green:0.67f blue:0.74f alpha:1.0f];
    [topBar addSubview:bottomLine];

    NSArray *items = [NSArray arrayWithObjects:
                      L(@"apps_segment_apps"),
                      L(@"apps_segment_hosts"),
                      L(@"apps_segment_rewrites"), nil];
    _modeSegment = [[UISegmentedControl alloc] initWithItems:items];
    _modeSegment.segmentedControlStyle = UISegmentedControlStyleBar;
    _modeSegment.tintColor = [UIColor colorWithRed:0.22f green:0.36f blue:0.56f alpha:1.0f];
    _modeSegment.frame = CGRectMake(8, 5, w - 16, 29);
    _modeSegment.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    _modeSegment.selectedSegmentIndex = PCAppsModeByApp;
    [_modeSegment addTarget:self action:@selector(modeChanged:) forControlEvents:UIControlEventValueChanged];
    [topBar addSubview:_modeSegment];
    [self.view addSubview:topBar];

    _tableView = [[UITableView alloc] initWithFrame:CGRectMake(0, 40, w, h - 40) style:UITableViewStyleGrouped];
    _tableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _tableView.dataSource = self;
    _tableView.delegate = self;
    _tableView.backgroundView = nil;
    _tableView.backgroundColor = [RetroUIKit groupedTableBackgroundColor];
    [self.view addSubview:_tableView];

    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(reloadData)
                                                 name:PCCaptureStoreDidChangeNotification
                                               object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(reloadData)
                                                 name:PCSettingsDidChangeNotification
                                               object:nil];
    [self reloadData];
}

- (void)viewWillAppear:(BOOL)animated
{
    [super viewWillAppear:animated];
    [self reloadData];
}

- (void)modeChanged:(id)sender
{
    [self reloadData];
}

- (void)reloadData
{
    _appItems = [[PCCaptureStore sharedStore] appSummaries] ?: [NSArray array];
    _hostItems = [[PCCaptureStore sharedStore] hostSummaries] ?: [NSArray array];
    NSDictionary *rules = [PCSettings sharedSettings].hostRewriteRules;
    _rewriteKeys = [[rules allKeys] sortedArrayUsingSelector:@selector(caseInsensitiveCompare:)] ?: [NSArray array];
    [_tableView reloadData];
}

- (void)addRewriteRuleTapped
{
    UIAlertView *alert = [[UIAlertView alloc] initWithTitle:L(@"rewrite_add")
                                                    message:L(@"rewrite_prompt_msg")
                                                   delegate:self
                                          cancelButtonTitle:L(@"cancel")
                                          otherButtonTitles:L(@"ok"), nil];
    alert.alertViewStyle = UIAlertViewStylePlainTextInput;
    UITextField *tf = [alert textFieldAtIndex:0];
    tf.placeholder = @"api.vineapp.com=api.divine.video";
    [alert show];
}

- (void)alertView:(UIAlertView *)alertView clickedButtonAtIndex:(NSInteger)buttonIndex
{
    if (buttonIndex == alertView.cancelButtonIndex) return;
    UITextField *tf = [alertView textFieldAtIndex:0];
    NSString *txt = [tf.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    NSRange eq = [txt rangeOfString:@"="];
    if (eq.location == NSNotFound) {
        eq = [txt rangeOfString:@"->"];
    }
    if (eq.location != NSNotFound && eq.location > 0) {
        NSString *src = [[txt substringToIndex:eq.location] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
        NSString *dst = [[txt substringFromIndex:eq.location + eq.length] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
        if ([src length] > 0 && [dst length] > 0) {
            [[PCSettings sharedSettings] setRewriteTarget:dst forHost:src];
            _modeSegment.selectedSegmentIndex = PCAppsModeRewrites;
            [self reloadData];
        }
    }
}

// ============================================================================
// UITableViewDataSource & UITableViewDelegate
// ============================================================================

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView
{
    return 1;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section
{
    NSInteger mode = _modeSegment.selectedSegmentIndex;
    if (mode == PCAppsModeByApp) {
        return [NSString stringWithFormat:L(@"sec_apps_fmt"), (unsigned long)[_appItems count]];
    } else if (mode == PCAppsModeByHost) {
        return [NSString stringWithFormat:L(@"sec_hosts_fmt"), (unsigned long)[_hostItems count]];
    } else {
        return [NSString stringWithFormat:L(@"sec_rewrites_fmt"), (unsigned long)[_rewriteKeys count]];
    }
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section
{
    if (_modeSegment.selectedSegmentIndex == PCAppsModeRewrites) {
        return L(@"apps_footer_rewrites");
    }
    return L(@"apps_footer_default");
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section
{
    NSInteger mode = _modeSegment.selectedSegmentIndex;
    if (mode == PCAppsModeByApp) return [_appItems count] ? [_appItems count] : 1;
    if (mode == PCAppsModeByHost) return [_hostItems count] ? [_hostItems count] : 1;
    return [_rewriteKeys count] + 1;
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath
{
    return 54.0f;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath
{
    static NSString * const kAppCell = @"PCAppsSummaryCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:kAppCell];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:kAppCell];
        cell.textLabel.font = [UIFont boldSystemFontOfSize:14.0f];
        cell.detailTextLabel.font = [UIFont systemFontOfSize:12.0f];
    }
    cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    cell.textLabel.textColor = [UIColor colorWithRed:0.10f green:0.18f blue:0.32f alpha:1.0f];
    cell.detailTextLabel.textColor = [UIColor colorWithWhite:0.35f alpha:1.0f];

    NSInteger mode = _modeSegment.selectedSegmentIndex;
    if (mode == PCAppsModeByApp) {
        if ([_appItems count] == 0) {
            cell.textLabel.text = L(@"no_apps_title");
            cell.detailTextLabel.text = L(@"no_apps_subtitle");
            cell.accessoryType = UITableViewCellAccessoryNone;
            return cell;
        }
        NSDictionary *item = [_appItems objectAtIndex:indexPath.row];
        NSString *appName = [item objectForKey:@"appName"] ?: @"App";
        NSString *bundleId = [item objectForKey:@"bundleId"] ?: @"unknown";
        NSInteger count = [[item objectForKey:@"count"] integerValue];
        NSInteger getC = [[item objectForKey:@"getCount"] integerValue];
        NSInteger postC = [[item objectForKey:@"postCount"] integerValue];
        NSInteger errC = [[item objectForKey:@"errorCount"] integerValue];
        long long bytes = [[item objectForKey:@"bytes"] longLongValue];

        cell.textLabel.text = [NSString stringWithFormat:@"%@ (%@)", appName, bundleId];
        cell.detailTextLabel.text = [NSString stringWithFormat:@"%ld (GET: %ld, POST: %ld, Err: %ld) • %@",
                                     (long)count, (long)getC, (long)postC, (long)errC, PCFormatBytes(bytes)];
    } else if (mode == PCAppsModeByHost) {
        if ([_hostItems count] == 0) {
            cell.textLabel.text = L(@"no_hosts_title");
            cell.detailTextLabel.text = nil;
            cell.accessoryType = UITableViewCellAccessoryNone;
            return cell;
        }
        NSDictionary *item = [_hostItems objectAtIndex:indexPath.row];
        NSString *host = [item objectForKey:@"host"] ?: @"unknown";
        NSInteger count = [[item objectForKey:@"count"] integerValue];
        NSInteger getC = [[item objectForKey:@"getCount"] integerValue];
        NSInteger postC = [[item objectForKey:@"postCount"] integerValue];
        NSInteger errC = [[item objectForKey:@"errorCount"] integerValue];
        long long bytes = [[item objectForKey:@"bytes"] longLongValue];

        NSString *rewritten = [[PCSettings sharedSettings] rewrittenHostForHost:host];
        cell.textLabel.text = [rewritten length]
            ? [NSString stringWithFormat:@"%@  ->  %@", host, rewritten]
            : host;
        cell.detailTextLabel.text = [NSString stringWithFormat:@"%ld (GET: %ld, POST: %ld, Err: %ld) • %@",
                                     (long)count, (long)getC, (long)postC, (long)errC, PCFormatBytes(bytes)];
    } else {
        if (indexPath.row == (NSInteger)[_rewriteKeys count]) {
            cell.textLabel.text = L(@"rewrite_add");
            cell.textLabel.textColor = [PCTheme primaryBlue];
            cell.detailTextLabel.text = L(@"rewrite_add_subtitle");
            cell.accessoryType = UITableViewCellAccessoryNone;
        } else {
            NSString *src = [_rewriteKeys objectAtIndex:indexPath.row];
            NSString *dst = [[PCSettings sharedSettings].hostRewriteRules objectForKey:src];
            cell.textLabel.text = [NSString stringWithFormat:@"%@  ->  %@", src, dst];
            cell.detailTextLabel.text = L(@"rewrite_tap_remove");
            cell.accessoryType = UITableViewCellAccessoryNone;
        }
    }

    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath
{
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    NSInteger mode = _modeSegment.selectedSegmentIndex;

    if (mode == PCAppsModeByApp) {
        if (indexPath.row >= (NSInteger)[_appItems count]) return;
        NSDictionary *item = [_appItems objectAtIndex:indexPath.row];
        NSString *bundleId = [item objectForKey:@"bundleId"];
        PCFeedViewController *vc = [[PCFeedViewController alloc] initWithAppBundleId:bundleId hostFilter:nil];
        [self.navigationController pushViewController:vc animated:YES];
    } else if (mode == PCAppsModeByHost) {
        if (indexPath.row >= (NSInteger)[_hostItems count]) return;
        NSDictionary *item = [_hostItems objectAtIndex:indexPath.row];
        NSString *host = [item objectForKey:@"host"];
        PCFeedViewController *vc = [[PCFeedViewController alloc] initWithAppBundleId:nil hostFilter:host];
        [self.navigationController pushViewController:vc animated:YES];
    } else {
        if (indexPath.row == (NSInteger)[_rewriteKeys count]) {
            [self addRewriteRuleTapped];
        } else {
            NSString *src = [_rewriteKeys objectAtIndex:indexPath.row];
            [RetroUIKit showActionSheetWithTitle:src
                                          inView:self.view
                               cancelButtonTitle:L(@"cancel")
                          destructiveButtonTitle:L(@"delete_rule")
                               otherButtonTitles:nil
                                         handler:^(NSInteger idx) {
                if (idx == 0) {
                    [[PCSettings sharedSettings] removeRewriteForHost:src];
                    [self reloadData];
                }
            }];
        }
    }
}

@end
