#import "CGBlocksViewController.h"
#import "CGDatabase.h"

@interface CGBlocksViewController () {
    UITableView *_tableView;
    UISearchBar *_searchBar;
    NSArray *_displayedBlocks;
}
@end

@implementation CGBlocksViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = [[NSBundle mainBundle] localizedStringForKey:@"TAB_BLOCKS" value:@"" table:nil];
    
    _searchBar = [[UISearchBar alloc] initWithFrame:CGRectMake(0, 0, self.view.bounds.size.width, 44)];
    _searchBar.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    _searchBar.delegate = self;
    _searchBar.barStyle = UIBarStyleBlack;
    _searchBar.placeholder = [[NSBundle mainBundle] localizedStringForKey:@"SEARCH_PLACEHOLDER" value:@"" table:nil];
    
    _tableView = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStylePlain];
    _tableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _tableView.dataSource = self;
    _tableView.delegate = self;
    _tableView.tableHeaderView = _searchBar;
    [self.view addSubview:_tableView];
    
    _displayedBlocks = [CGDatabase sharedDatabase].blocks;
}

#pragma mark - Table View Data Source

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return _displayedBlocks.count;
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath {
    return 64.0;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *CellId = @"BlockCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:CellId];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:CellId];
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
    }
    
    CGBlockItem *b = _displayedBlocks[indexPath.row];
    cell.textLabel.text = [NSString stringWithFormat:@"%@  [%@]", b.name, b.category];
    cell.textLabel.font = [UIFont boldSystemFontOfSize:15.0];
    cell.detailTextLabel.numberOfLines = 2;
    cell.detailTextLabel.font = [UIFont systemFontOfSize:12.0];
    cell.detailTextLabel.text = [NSString stringWithFormat:@"Tool: %@ | Hardness: %@ | Blast: %@\n%@", b.tool, b.hardness, b.blastResistance, b.notes];
    
    return cell;
}

#pragma mark - Search Bar Delegate

- (void)searchBar:(UISearchBar *)searchBar textDidChange:(NSString *)searchText {
    _displayedBlocks = [[CGDatabase sharedDatabase] filterBlocksWithQuery:searchText];
    [_tableView reloadData];
}

- (void)searchBarSearchButtonClicked:(UISearchBar *)searchBar {
    [searchBar resignFirstResponder];
}

@end
