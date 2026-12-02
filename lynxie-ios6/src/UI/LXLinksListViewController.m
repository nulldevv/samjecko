#import "LXLinksListViewController.h"
#import "LXCommon.h"

@interface LXLinksListViewController () <UITableViewDataSource, UITableViewDelegate, UISearchBarDelegate> {
    NSArray *_allLinks;
    NSArray *_filteredLinks;
    UITableView *_tableView;
    UISearchBar *_searchBar;
    NSString *_pageTitle;
}
@end

@implementation LXLinksListViewController

- (instancetype)initWithLinks:(NSArray *)links pageTitle:(NSString *)pageTitle
{
    self = [super init];
    if (self) {
        _allLinks = [links copy] ?: [NSArray array];
        _filteredLinks = _allLinks;
        _pageTitle = [pageTitle copy] ?: @"Links";
        self.title = [NSString stringWithFormat:@"%@ (%lu)", L(@"LINKS_LIST"), (unsigned long)_allLinks.count];
    }
    return self;
}

- (void)viewDidLoad
{
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor whiteColor];

    self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:L(@"DONE")
                                                                             style:UIBarButtonItemStyleDone
                                                                            target:self
                                                                            action:@selector(dismissAction)];

    _searchBar = [[UISearchBar alloc] initWithFrame:CGRectMake(0, 0, self.view.bounds.size.width, 44)];
    _searchBar.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    _searchBar.delegate = self;
    _searchBar.placeholder = L(@"SEARCH_OR_ENTER_URL");

    _tableView = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStylePlain];
    _tableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _tableView.dataSource = self;
    _tableView.delegate = self;
    _tableView.tableHeaderView = _searchBar;
    [self.view addSubview:_tableView];
}

- (void)dismissAction
{
    [self dismissViewControllerAnimated:YES completion:NULL];
}

#pragma mark - UISearchBarDelegate

- (void)searchBar:(UISearchBar *)searchBar textDidChange:(NSString *)searchText
{
    if (searchText.length == 0) {
        _filteredLinks = _allLinks;
    } else {
        NSPredicate *pred = [NSPredicate predicateWithFormat:@"title CONTAINS[cd] %@ OR rawHref CONTAINS[cd] %@", searchText, searchText];
        _filteredLinks = [_allLinks filteredArrayUsingPredicate:pred];
    }
    [_tableView reloadData];
}

- (void)searchBarSearchButtonClicked:(UISearchBar *)searchBar
{
    [searchBar resignFirstResponder];
}

#pragma mark - UITableViewDataSource

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section
{
    return _filteredLinks.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath
{
    static NSString *CellId = @"LXLinkCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:CellId];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:CellId];
        cell.textLabel.font = [UIFont boldSystemFontOfSize:15];
        cell.detailTextLabel.font = [UIFont systemFontOfSize:12];
        cell.detailTextLabel.textColor = [UIColor grayColor];
    }

    LXLink *link = _filteredLinks[indexPath.row];
    cell.textLabel.text = [NSString stringWithFormat:@"[%lu] %@", (unsigned long)link.index, link.title];
    cell.detailTextLabel.text = link.url ? link.url.absoluteString : link.rawHref;
    return cell;
}

#pragma mark - UITableViewDelegate

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath
{
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    LXLink *link = _filteredLinks[indexPath.row];
    if ([self.delegate respondsToSelector:@selector(linksListDidSelectLink:)]) {
        [self.delegate linksListDidSelectLink:link];
    }
    [self dismissViewControllerAnimated:YES completion:NULL];
}

@end
