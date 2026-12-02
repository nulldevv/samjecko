#import "RDFeedViewController.h"
#import "RDPost.h"
#import "RDPostDetailViewController.h"
#import "NKNet.h"
#import <QuartzCore/QuartzCore.h>

@interface RDFeedViewController () <UISearchBarDelegate> {
    UITableView *_tableView;
    UISearchBar *_searchBar;
    UISegmentedControl *_sortSeg;
    NSArray *_posts;
    UIRefreshControl *_refreshControl;
    UIActivityIndicatorView *_spinner;
    UILabel *_emptyLabel;
    NSMutableDictionary *_thumbCache;
    BOOL _isSearching;
    NSString *_activeQuery;
}
@end

@implementation RDFeedViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    NSString *subName = self.subreddit.length > 0 ? self.subreddit : @"popular";
    self.title = [NSString stringWithFormat:@"r/%@", subName];
    _thumbCache = [NSMutableDictionary dictionary];
    
    // Sort control in header
    _sortSeg = [[UISegmentedControl alloc] initWithItems:@[NSLocalizedString(@"HOT", nil), NSLocalizedString(@"NEW", nil), NSLocalizedString(@"TOP", nil)]];
    _sortSeg.segmentedControlStyle = UISegmentedControlStyleBar;
    _sortSeg.tintColor = [UIColor colorWithRed:0.86 green:0.24 blue:0.08 alpha:1.0];
    _sortSeg.selectedSegmentIndex = 0;
    [_sortSeg addTarget:self action:@selector(sortChanged:) forControlEvents:UIControlEventValueChanged];
    self.navigationItem.titleView = _sortSeg;
    
    _searchBar = [[UISearchBar alloc] initWithFrame:CGRectMake(0, 0, self.view.bounds.size.width, 44)];
    _searchBar.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    _searchBar.delegate = self;
    _searchBar.placeholder = [NSString stringWithFormat:NSLocalizedString(@"SEARCH_POSTS_IN", nil), subName];
    _searchBar.tintColor = [UIColor colorWithRed:0.86 green:0.24 blue:0.08 alpha:1.0];
    
    _tableView = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStylePlain];
    _tableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _tableView.dataSource = self;
    _tableView.delegate = self;
    _tableView.tableHeaderView = _searchBar;
    [self.view addSubview:_tableView];
    
    if ([UIRefreshControl class]) {
        _refreshControl = [[UIRefreshControl alloc] init];
        [_refreshControl addTarget:self action:@selector(refreshTriggered) forControlEvents:UIControlEventValueChanged];
        [_tableView addSubview:_refreshControl];
    }
    
    _spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleGray];
    _spinner.center = CGPointMake(self.view.bounds.size.width / 2.0, 180);
    _spinner.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin;
    _spinner.hidesWhenStopped = YES;
    [self.view addSubview:_spinner];
    
    _emptyLabel = [[UILabel alloc] initWithFrame:CGRectMake(20, 180, self.view.bounds.size.width - 40, 44)];
    _emptyLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    _emptyLabel.textColor = [UIColor grayColor];
    _emptyLabel.font = [UIFont systemFontOfSize:14.0];
    _emptyLabel.numberOfLines = 2;
    _emptyLabel.textAlignment = (NSTextAlignment)1;
    _emptyLabel.text = NSLocalizedString(@"LOADING_POSTS", nil);
    [self.view addSubview:_emptyLabel];
    
    [self loadFeed];
}

- (void)refreshTriggered {
    if (_isSearching && _activeQuery.length > 0) {
        [self executeSearch:_activeQuery];
    } else {
        [self loadFeed];
    }
}

- (void)sortChanged:(UISegmentedControl *)seg {
    _isSearching = NO;
    _searchBar.text = @"";
    [_searchBar resignFirstResponder];
    [_searchBar setShowsCancelButton:NO animated:YES];
    [self loadFeed];
}

- (void)loadFeed {
    NSString *sort = @"hot";
    if (_sortSeg.selectedSegmentIndex == 1) sort = @"new";
    else if (_sortSeg.selectedSegmentIndex == 2) sort = @"top";
    
    [_spinner startAnimating];
    _emptyLabel.hidden = (_posts.count > 0);
    
    [[RDFeedStore sharedStore] fetchPostsForSubreddit:self.subreddit sort:sort completion:^(NSArray *posts, NSError *error) {
        [_spinner stopAnimating];
        _posts = posts ?: @[];
        _emptyLabel.hidden = (_posts.count > 0);
        if (_posts.count == 0) {
            _emptyLabel.text = NSLocalizedString(@"NO_POSTS", nil);
        }
        [_tableView reloadData];
        if (_refreshControl.isRefreshing) {
            [_refreshControl endRefreshing];
        }
    }];
}

- (void)executeSearch:(NSString *)query {
    NSString *trimmed = [query stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (trimmed.length == 0) {
        _isSearching = NO;
        [self loadFeed];
        return;
    }
    _isSearching = YES;
    _activeQuery = trimmed;
    [_spinner startAnimating];
    _emptyLabel.hidden = YES;

    [[RDFeedStore sharedStore] searchPostsWithQuery:trimmed inSubreddit:self.subreddit completion:^(NSArray *posts, NSError *error) {
        [_spinner stopAnimating];
        _posts = posts ?: @[];
        _emptyLabel.hidden = (_posts.count > 0);
        if (_posts.count == 0) {
            _emptyLabel.text = [NSString stringWithFormat:NSLocalizedString(@"NO_MATCHING_POSTS", nil), trimmed];
        }
        [_tableView reloadData];
        if (_refreshControl.isRefreshing) {
            [_refreshControl endRefreshing];
        }
    }];
}

#pragma mark - UISearchBarDelegate

- (void)searchBarTextDidBeginEditing:(UISearchBar *)searchBar {
    [searchBar setShowsCancelButton:YES animated:YES];
}

- (void)searchBarCancelButtonClicked:(UISearchBar *)searchBar {
    [searchBar resignFirstResponder];
    [searchBar setShowsCancelButton:NO animated:YES];
    if (_isSearching) {
        searchBar.text = @"";
        _isSearching = NO;
        [self loadFeed];
    }
}

- (void)searchBarSearchButtonClicked:(UISearchBar *)searchBar {
    [searchBar resignFirstResponder];
    [searchBar setShowsCancelButton:NO animated:YES];
    [self executeSearch:searchBar.text];
}

#pragma mark - Table View Data Source

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return _posts.count;
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath {
    return 76.0;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *CellId = @"PostCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:CellId];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:CellId];
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        cell.imageView.layer.cornerRadius = 4.0;
        cell.imageView.layer.masksToBounds = YES;
    }
    
    RDPost *p = _posts[indexPath.row];
    cell.textLabel.text = p.title;
    cell.textLabel.numberOfLines = 2;
    cell.textLabel.font = [UIFont boldSystemFontOfSize:13.5];
    
    cell.detailTextLabel.text = [NSString stringWithFormat:@"+%@  •  %@ comments  •  r/%@  •  u/%@  •  %@",
                                 [p formattedScore], [p formattedComments], p.subreddit, p.author, [p timeAgo]];
    cell.detailTextLabel.font = [UIFont systemFontOfSize:11.5];
    cell.detailTextLabel.textColor = [UIColor darkGrayColor];
    
    if ([p.thumbnail hasPrefix:@"http"]) {
        UIImage *cached = _thumbCache[p.thumbnail];
        if (cached) {
            cell.imageView.image = cached;
        } else {
            cell.imageView.image = nil;
            NSString *tUrl = p.thumbnail;
            NKImage(tUrl, ^(UIImage *img) {
                if (img) {
                    UIGraphicsBeginImageContextWithOptions(CGSizeMake(48, 48), YES, 0.0);
                    [img drawInRect:CGRectMake(0, 0, 48, 48)];
                    UIImage *small = UIGraphicsGetImageFromCurrentImageContext();
                    UIGraphicsEndImageContext();
                    if (small) {
                        _thumbCache[tUrl] = small;
                        UITableViewCell *vis = [tableView cellForRowAtIndexPath:indexPath];
                        if (vis) {
                            vis.imageView.image = small;
                            [vis setNeedsLayout];
                        }
                    }
                }
            });
        }
    } else {
        cell.imageView.image = nil;
    }
    
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    [_searchBar resignFirstResponder];
    RDPost *p = _posts[indexPath.row];
    RDPostDetailViewController *detailVC = [[RDPostDetailViewController alloc] init];
    detailVC.post = p;
    [self.navigationController pushViewController:detailVC animated:YES];
}

@end
