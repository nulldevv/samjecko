#import "TRTorrentListViewController.h"
#import "TRTheme.h"
#import "TRCommon.h"
#import "TRTorrentManager.h"
#import "TRTorrentCell.h"
#import "TRTorrentDetailViewController.h"
#import "TRAddTorrentViewController.h"

@interface TRTorrentListViewController () <UITableViewDataSource, UITableViewDelegate, UISearchBarDelegate, TRAddTorrentDelegate> {
    UITableView *_tableView;
    UISegmentedControl *_filterSegment;
    UISearchBar *_searchBar;
    UIView *_statusBar;
    UILabel *_statusLabel;
    NSArray *_filteredTorrents;
}
@end

@implementation TRTorrentListViewController

- (void)viewDidLoad
{
    [super viewDidLoad];
    self.title = L(@"Torrenter");

    self.navigationItem.leftBarButtonItem = self.editButtonItem;
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemAdd target:self action:@selector(addTorrentTapped)];

    CGFloat w = self.view.bounds.size.width;

    // Filter Segmented Control
    _filterSegment = [[UISegmentedControl alloc] initWithItems:@[L(@"All"), L(@"Active"), L(@"Downloading"), L(@"Completed"), L(@"Paused")]];
    _filterSegment.frame = CGRectMake(10, 8, w - 20, 30);
    _filterSegment.segmentedControlStyle = UISegmentedControlStyleBar;
    _filterSegment.selectedSegmentIndex = 0;
    _filterSegment.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    [_filterSegment addTarget:self action:@selector(filterChanged) forControlEvents:UIControlEventValueChanged];

    UIView *headerView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, w, 88)];
    [headerView addSubview:_filterSegment];

    // Search Bar
    _searchBar = [[UISearchBar alloc] initWithFrame:CGRectMake(0, 44, w, 44)];
    _searchBar.placeholder = L(@"Search torrents...");
    _searchBar.delegate = self;
    _searchBar.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    [headerView addSubview:_searchBar];

    // Table View
    _tableView = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStylePlain];
    _tableView.dataSource = self;
    _tableView.delegate = self;
    _tableView.tableHeaderView = headerView;
    _tableView.rowHeight = [TRTorrentCell rowHeight];
    _tableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [self.view addSubview:_tableView];

    // Bottom Speed / Summary Status Bar
    _statusBar = [[UIView alloc] initWithFrame:CGRectMake(0, self.view.bounds.size.height - 24, w, 24)];
    _statusBar.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleTopMargin;
    _statusLabel = [[UILabel alloc] initWithFrame:_statusBar.bounds];
    _statusLabel.font = [UIFont boldSystemFontOfSize:11];
    _statusLabel.textAlignment = UITextAlignmentCenter;
    _statusLabel.backgroundColor = [UIColor clearColor];
    _statusLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [_statusBar addSubview:_statusLabel];
    [self.view addSubview:_statusBar];

    [self applyTheme];
    [self filterChanged];

    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(applyTheme) name:TRThemeDidChangeNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(torrentsUpdated) name:TRTorrentsUpdatedNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(statusUpdated) name:TRTorrentStatusDidChangeNotification object:nil];
}

- (void)dealloc
{
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)viewWillAppear:(BOOL)animated
{
    [super viewWillAppear:animated];
    [self filterChanged];
}

- (void)applyTheme
{
    TRTheme *th = [TRTheme shared];
    self.view.backgroundColor = [th backgroundColor];
    _tableView.backgroundColor = [th tableBackgroundColor];
    _tableView.separatorColor = [th separatorColor];
    _statusBar.backgroundColor = [th cellBackgroundColor];
    _statusLabel.textColor = [th secondaryTextColor];
    _searchBar.barStyle = th.isDark ? UIBarStyleBlack : UIBarStyleDefault;
    [_tableView reloadData];
}

- (void)torrentsUpdated
{
    [self filterChanged];
}

- (void)statusUpdated
{
    // Update bottom status bar
    double dl = [TRTorrentManager sharedManager].totalDownloadSpeed;
    double ul = [TRTorrentManager sharedManager].totalUploadSpeed;
    NSUInteger total = [TRTorrentManager sharedManager].torrents.count;
    _statusLabel.text = [NSString stringWithFormat:@"%lu %@ • ↓ %@ • ↑ %@", (unsigned long)total, L(@"torrents"), TRFormatSpeed(dl), TRFormatSpeed(ul)];

    [_tableView reloadData];
}

- (void)filterChanged
{
    NSArray *all = [TRTorrentManager sharedManager].torrents;
    NSInteger filterIdx = _filterSegment.selectedSegmentIndex;
    NSString *searchQuery = [_searchBar.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];

    NSMutableArray *filtered = [NSMutableArray array];
    for (TRTorrent *t in all) {
        BOOL matchesFilter = YES;
        if (filterIdx == 1) { // Active
            matchesFilter = (t.state == TRTorrentStateDownloading || t.state == TRTorrentStateSeeding);
        } else if (filterIdx == 2) { // Downloading
            matchesFilter = (t.state == TRTorrentStateDownloading);
        } else if (filterIdx == 3) { // Completed
            matchesFilter = (t.state == TRTorrentStateCompleted);
        } else if (filterIdx == 4) { // Paused
            matchesFilter = (t.state == TRTorrentStatePaused || t.state == TRTorrentStateQueued);
        }

        if (matchesFilter && searchQuery.length) {
            matchesFilter = ([t.name rangeOfString:searchQuery options:NSCaseInsensitiveSearch].location != NSNotFound);
        }

        if (matchesFilter) {
            [filtered addObject:t];
        }
    }

    _filteredTorrents = [filtered copy];
    [self statusUpdated];
    [_tableView reloadData];
}

- (void)addTorrentTapped
{
    TRAddTorrentViewController *addVC = [[TRAddTorrentViewController alloc] init];
    addVC.delegate = self;
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:addVC];
    [self presentModalViewController:nav animated:YES];
}

- (void)didAddTorrentSuccessfully
{
    [self filterChanged];
}

- (void)setEditing:(BOOL)editing animated:(BOOL)animated
{
    [super setEditing:editing animated:animated];
    [_tableView setEditing:editing animated:animated];
}

#pragma mark - Table View Data Source

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView
{
    return 1;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section
{
    return _filteredTorrents.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath
{
    static NSString *cellId = @"TRTorrentCell";
    TRTorrentCell *cell = [tableView dequeueReusableCellWithIdentifier:cellId];
    if (!cell) {
        cell = [[TRTorrentCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:cellId];
    }

    TRTorrent *torrent = _filteredTorrents[indexPath.row];
    cell.torrent = torrent;
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath
{
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    TRTorrent *torrent = _filteredTorrents[indexPath.row];
    TRTorrentDetailViewController *detailVC = [[TRTorrentDetailViewController alloc] init];
    detailVC.torrent = torrent;
    [self.navigationController pushViewController:detailVC animated:YES];
}

- (void)tableView:(UITableView *)tableView commitEditingStyle:(UITableViewCellEditingStyle)editingStyle forRowAtIndexPath:(NSIndexPath *)indexPath
{
    if (editingStyle == UITableViewCellEditingStyleDelete) {
        TRTorrent *torrent = _filteredTorrents[indexPath.row];
        [[TRTorrentManager sharedManager] removeTorrent:torrent deleteFiles:NO];
    }
}

#pragma mark - Search Bar Delegate

- (void)searchBar:(UISearchBar *)searchBar textDidChange:(NSString *)searchText
{
    [self filterChanged];
}

- (void)searchBarSearchButtonClicked:(UISearchBar *)searchBar
{
    [searchBar resignFirstResponder];
}

@end
