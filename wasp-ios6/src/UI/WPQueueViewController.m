// WPQueueViewController.m - Table view of the active Now Playing queue.
#import "WPQueueViewController.h"
#import "WPClient.h"
#import "WPTheme.h"
#import "WPCommon.h"

@interface WPQueueViewController () <UITableViewDataSource, UITableViewDelegate> {
    UITableView *_tableView;
    UIControl *_refreshControl;
    UILabel *_emptyLabel;
}
@end

@implementation WPQueueViewController

- (void)viewDidLoad
{
    [super viewDidLoad];

    self.title = L(@"Queue");
    self.view.backgroundColor = [WPTheme charcoalColor];

    _tableView = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStylePlain];
    _tableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _tableView.backgroundColor = [UIColor clearColor];
    _tableView.separatorColor = [WPTheme separatorColor];
    _tableView.dataSource = self;
    _tableView.delegate = self;
    [self.view addSubview:_tableView];

    Class refreshClass = NSClassFromString(@"UIRefreshControl");
    if (refreshClass) {
        _refreshControl = [[refreshClass alloc] init];
        [_refreshControl performSelector:@selector(setTintColor:) withObject:[WPTheme amberColor]];
        [_refreshControl addTarget:self action:@selector(handleRefresh) forControlEvents:UIControlEventValueChanged];
        [_tableView addSubview:_refreshControl];
    }

    _emptyLabel = [[UILabel alloc] initWithFrame:self.view.bounds];
    _emptyLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _emptyLabel.backgroundColor = [UIColor clearColor];
    _emptyLabel.textColor = [WPTheme textSecondaryColor];
    _emptyLabel.font = [UIFont italicSystemFontOfSize:16.0];
    _emptyLabel.textAlignment = UITextAlignmentCenter;
    _emptyLabel.text = L(@"Empty Queue");
    _emptyLabel.hidden = YES;
    [self.view addSubview:_emptyLabel];

    UIBarButtonItem *refreshItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemRefresh
                                                                                 target:self
                                                                                 action:@selector(handleRefresh)];
    self.navigationItem.rightBarButtonItem = refreshItem;

    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(handleQueueUpdated)
                                                 name:WPQueueDidChangeNotification
                                               object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(handleTrackUpdated)
                                                 name:WPTrackDidChangeNotification
                                               object:nil];

    [self handleQueueUpdated];
}

- (void)dealloc
{
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)viewWillAppear:(BOOL)animated
{
    [super viewWillAppear:animated];
    if ([WPClient sharedClient].connectionState == WPConnectionStateConnected) {
        [[WPClient sharedClient] requestQueue];
    }
}

- (void)handleRefresh
{
    [[WPClient sharedClient] requestQueue];
    [self performSelector:@selector(endRefreshing) withObject:nil afterDelay:1.5];
}

- (void)endRefreshing
{
    if ([_refreshControl respondsToSelector:@selector(endRefreshing)]) {
        [_refreshControl performSelector:@selector(endRefreshing)];
    }
}

- (void)handleQueueUpdated
{
    NSArray *items = [WPClient sharedClient].queueItems;
    _emptyLabel.hidden = ([items count] > 0);
    [_tableView reloadData];
    [self endRefreshing];
}

- (void)handleTrackUpdated
{
    [_tableView reloadData];
}

#pragma mark - UITableViewDataSource & Delegate

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section
{
    return [[WPClient sharedClient].queueItems count];
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath
{
    static NSString *CellId = @"QueueItemCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:CellId];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:CellId];
        cell.backgroundColor = [WPTheme cardBackgroundColor];
        cell.textLabel.font = [UIFont boldSystemFontOfSize:15.0];
        cell.detailTextLabel.font = [UIFont systemFontOfSize:13.0];
    }

    WPQueueItem *item = [WPClient sharedClient].queueItems[indexPath.row];
    WPTrack *current = [WPClient sharedClient].currentTrack;

    cell.textLabel.text = [NSString stringWithFormat:@"%ld. %@", (long)(indexPath.row + 1), item.title];

    NSString *sub = item.artist ?: @"";
    if (item.durationMs > 0) {
        sub = [sub stringByAppendingFormat:@" • %@", [item formattedDuration]];
    }
    cell.detailTextLabel.text = sub;

    // Highlight currently playing track
    BOOL isCurrent = [current.title isEqualToString:item.title] && [current.artist isEqualToString:item.artist];
    if (isCurrent) {
        cell.textLabel.textColor = [WPTheme amberColor];
        cell.detailTextLabel.textColor = [WPTheme amberLightColor];
        cell.accessoryType = UITableViewCellAccessoryCheckmark;
    } else {
        cell.textLabel.textColor = [WPTheme textPrimaryColor];
        cell.detailTextLabel.textColor = [WPTheme textSecondaryColor];
        cell.accessoryType = UITableViewCellAccessoryNone;
    }

    return cell;
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath
{
    return 48.0;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath
{
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    WPQueueItem *item = [WPClient sharedClient].queueItems[indexPath.row];
    [[WPClient sharedClient] playQueueIndex:item.index];
}

- (BOOL)tableView:(UITableView *)tableView canEditRowAtIndexPath:(NSIndexPath *)indexPath
{
    return YES;
}

- (void)tableView:(UITableView *)tableView commitEditingStyle:(UITableViewCellEditingStyle)editingStyle forRowAtIndexPath:(NSIndexPath *)indexPath
{
    if (editingStyle == UITableViewCellEditingStyleDelete) {
        WPQueueItem *item = [WPClient sharedClient].queueItems[indexPath.row];
        [[WPClient sharedClient] removeQueueIndex:item.index];

        NSMutableArray *mutable = [[WPClient sharedClient].queueItems mutableCopy];
        if (indexPath.row < (NSInteger)[mutable count]) {
            [mutable removeObjectAtIndex:indexPath.row];
            [WPClient sharedClient].queueItems = [mutable copy];
            [tableView deleteRowsAtIndexPaths:@[indexPath] withRowAnimation:UITableViewRowAnimationAutomatic];
        }
    }
}

@end
