// WPPlaylistsViewController.m - Table view of MusicBee playlists.
#import "WPPlaylistsViewController.h"
#import "WPClient.h"
#import "WPTheme.h"
#import "WPCommon.h"

@interface WPPlaylistsViewController () <UITableViewDataSource, UITableViewDelegate> {
    UITableView *_tableView;
    UIControl *_refreshControl;
    UILabel *_emptyLabel;
}
@end

@implementation WPPlaylistsViewController

- (void)viewDidLoad
{
    [super viewDidLoad];

    self.title = L(@"Playlists");
    self.view.backgroundColor = [WPTheme charcoalColor];

    _tableView = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStyleGrouped];
    _tableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _tableView.backgroundColor = [UIColor clearColor];
    _tableView.dataSource = self;
    _tableView.delegate = self;
    [self.view addSubview:_tableView];

    Class refreshClass = NSClassFromString(@"UIRefreshControl");
    if (refreshClass) {
        _refreshControl = [[refreshClass alloc] init];
        [_refreshControl performSelector:@selector(setTintColor:) withObject:[WPTheme amberColor]];
        [_refreshControl addTarget:self action:@selector(handleRefresh) forControlEvents:UIControlEventValueChanged];
        [_tableView addSubview:_refreshControl];
    } else {
        // Keep manual refresh available on iOS 5, which has no pull-to-refresh control.
        self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc]
            initWithBarButtonSystemItem:UIBarButtonSystemItemRefresh
                                target:self action:@selector(handleRefresh)];
    }

    _emptyLabel = [[UILabel alloc] initWithFrame:self.view.bounds];
    _emptyLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _emptyLabel.backgroundColor = [UIColor clearColor];
    _emptyLabel.textColor = [WPTheme textSecondaryColor];
    _emptyLabel.font = [UIFont italicSystemFontOfSize:16.0];
    _emptyLabel.textAlignment = UITextAlignmentCenter;
    _emptyLabel.text = L(@"No Playlists Found");
    _emptyLabel.hidden = YES;
    [self.view addSubview:_emptyLabel];

    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(handlePlaylistsUpdated)
                                                 name:WPPlaylistsDidChangeNotification
                                               object:nil];

    [self handlePlaylistsUpdated];
}

- (void)dealloc
{
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)viewWillAppear:(BOOL)animated
{
    [super viewWillAppear:animated];
    if ([WPClient sharedClient].connectionState == WPConnectionStateConnected) {
        [[WPClient sharedClient] requestPlaylists];
    }
}

- (void)handleRefresh
{
    [[WPClient sharedClient] requestPlaylists];
    [self performSelector:@selector(endRefreshing) withObject:nil afterDelay:1.5];
}

- (void)endRefreshing
{
    if ([_refreshControl respondsToSelector:@selector(endRefreshing)]) {
        [_refreshControl performSelector:@selector(endRefreshing)];
    }
}

- (void)handlePlaylistsUpdated
{
    NSArray *list = [WPClient sharedClient].playlists;
    _emptyLabel.hidden = ([list count] > 0);
    [_tableView reloadData];
    [self endRefreshing];
}

#pragma mark - UITableViewDataSource & Delegate

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView
{
    return 1;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section
{
    return [[WPClient sharedClient].playlists count];
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath
{
    static NSString *CellId = @"PlaylistCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:CellId];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:CellId];
        cell.backgroundColor = [WPTheme cardBackgroundColor];
        cell.textLabel.textColor = [WPTheme textPrimaryColor];
        cell.textLabel.font = [UIFont boldSystemFontOfSize:16.0];
        cell.detailTextLabel.textColor = [WPTheme amberLightColor];
        cell.detailTextLabel.font = [UIFont systemFontOfSize:14.0];
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    }

    WPPlaylist *pl = [WPClient sharedClient].playlists[indexPath.row];
    cell.textLabel.text = pl.name;
    cell.detailTextLabel.text = pl.trackCount > 0 ? [NSString stringWithFormat:@"%ld %@", (long)pl.trackCount, L(@"Tracks")] : @"";

    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath
{
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    WPPlaylist *pl = [WPClient sharedClient].playlists[indexPath.row];
    [[WPClient sharedClient] playPlaylistNamed:pl.name];
}

@end
