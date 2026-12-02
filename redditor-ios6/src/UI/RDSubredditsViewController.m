#import "RDSubredditsViewController.h"
#import "RDFeedViewController.h"
#import "RDPost.h"

@interface RDSubredditsViewController () <UISearchBarDelegate> {
    UITableView *_tableView;
    UISearchBar *_searchBar;
    NSArray *_subreddits;
    BOOL _isSearching;
}
@end

@implementation RDSubredditsViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = NSLocalizedString(@"TAB_SUBREDDITS", nil);
    self.view.backgroundColor = [UIColor colorWithRed:0.94 green:0.92 blue:0.90 alpha:1.0];
    
    UIBarButtonItem *customBtn = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemAdd
                                                                               target:self
                                                                               action:@selector(customSubredditTapped)];
    self.navigationItem.rightBarButtonItem = customBtn;
    
    _subreddits = [RDFeedStore sharedStore].defaultSubreddits;
    
    _searchBar = [[UISearchBar alloc] initWithFrame:CGRectMake(0, 0, self.view.bounds.size.width, 44)];
    _searchBar.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    _searchBar.delegate = self;
    _searchBar.placeholder = NSLocalizedString(@"SEARCH_SUBS", nil);
    _searchBar.tintColor = [UIColor colorWithRed:0.86 green:0.24 blue:0.08 alpha:1.0];
    
    _tableView = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStyleGrouped];
    _tableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _tableView.backgroundColor = [UIColor clearColor];
    _tableView.backgroundView = nil;
    _tableView.dataSource = self;
    _tableView.delegate = self;
    _tableView.tableHeaderView = _searchBar;
    [self.view addSubview:_tableView];
}

- (void)customSubredditTapped {
    UIAlertView *alert = [[UIAlertView alloc] initWithTitle:NSLocalizedString(@"GO_TO_SUB", nil)
                                                    message:NSLocalizedString(@"ENTER_SUB", nil)
                                                   delegate:self
                                          cancelButtonTitle:NSLocalizedString(@"CANCEL", nil)
                                          otherButtonTitles:NSLocalizedString(@"OPEN", nil), nil];
    alert.alertViewStyle = UIAlertViewStylePlainTextInput;
    [alert show];
}

- (void)alertView:(UIAlertView *)alertView clickedButtonAtIndex:(NSInteger)buttonIndex {
    if (buttonIndex == 1) {
        UITextField *tf = [alertView textFieldAtIndex:0];
        NSString *name = [tf.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        if ([name hasPrefix:@"r/"]) name = [name substringFromIndex:2];
        if (name.length > 0) {
            RDFeedViewController *feedVC = [[RDFeedViewController alloc] init];
            feedVC.subreddit = name;
            [self.navigationController pushViewController:feedVC animated:YES];
        }
    }
}

#pragma mark - UISearchBarDelegate

- (void)searchBarTextDidBeginEditing:(UISearchBar *)searchBar {
    [searchBar setShowsCancelButton:YES animated:YES];
}

- (void)searchBarCancelButtonClicked:(UISearchBar *)searchBar {
    [searchBar resignFirstResponder];
    [searchBar setShowsCancelButton:NO animated:YES];
    searchBar.text = @"";
    _isSearching = NO;
    _subreddits = [RDFeedStore sharedStore].defaultSubreddits;
    [_tableView reloadData];
}

- (void)searchBar:(UISearchBar *)searchBar textDidChange:(NSString *)searchText {
    NSString *trimmed = [searchText stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (trimmed.length == 0) {
        _isSearching = NO;
        _subreddits = [RDFeedStore sharedStore].defaultSubreddits;
        [_tableView reloadData];
    }
}

- (void)searchBarSearchButtonClicked:(UISearchBar *)searchBar {
    [searchBar resignFirstResponder];
    [searchBar setShowsCancelButton:NO animated:YES];
    NSString *q = [searchBar.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (q.length == 0) return;
    _isSearching = YES;
    [[RDFeedStore sharedStore] searchSubredditsWithQuery:q completion:^(NSArray *subreddits, NSError *error) {
        _subreddits = subreddits ?: @[];
        [_tableView reloadData];
    }];
}

#pragma mark - Table View Data Source

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return _isSearching ? 1 : 2;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (!_isSearching && section == 0) return 2;
    return _subreddits.count;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    if (_isSearching) return NSLocalizedString(@"MATCHING_SUBS", nil);
    if (section == 0) return NSLocalizedString(@"FEEDS", nil);
    return NSLocalizedString(@"COMMUNITIES", nil);
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *CellId = @"SubredditCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:CellId];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:CellId];
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    }
    
    if (!_isSearching && indexPath.section == 0) {
        cell.textLabel.text = (indexPath.row == 0) ? NSLocalizedString(@"POPULAR_FEED", nil) : NSLocalizedString(@"ALL_FEED", nil);
    } else {
        cell.textLabel.text = [NSString stringWithFormat:@"r/%@", _subreddits[indexPath.row]];
    }
    cell.textLabel.font = [UIFont boldSystemFontOfSize:16.0];
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    [_searchBar resignFirstResponder];
    NSString *sub;
    if (!_isSearching && indexPath.section == 0) {
        sub = (indexPath.row == 0) ? @"popular" : @"all";
    } else {
        sub = _subreddits[indexPath.row];
    }
    
    RDFeedViewController *feedVC = [[RDFeedViewController alloc] init];
    feedVC.subreddit = sub;
    [self.navigationController pushViewController:feedVC animated:YES];
}

@end
