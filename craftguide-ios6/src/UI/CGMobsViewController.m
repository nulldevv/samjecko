#import "CGMobsViewController.h"
#import "CGDatabase.h"

@interface CGMobsViewController () {
    UITableView *_tableView;
    UISearchBar *_searchBar;
    NSArray *_displayedMobs;
}
@end

@implementation CGMobsViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = [[NSBundle mainBundle] localizedStringForKey:@"TAB_MOBS" value:@"" table:nil];
    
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
    
    _displayedMobs = [CGDatabase sharedDatabase].mobs;
}

#pragma mark - Table View Data Source

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return _displayedMobs.count;
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath {
    return 74.0;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *CellId = @"MobCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:CellId];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:CellId];
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
    }
    
    CGMob *m = _displayedMobs[indexPath.row];
    cell.textLabel.text = [NSString stringWithFormat:@"%@  (%@)", m.name, m.type];
    if ([m.type isEqualToString:@"Hostile"] || [m.type isEqualToString:@"Boss"]) {
        cell.textLabel.textColor = [UIColor colorWithRed:0.8 green:0.1 blue:0.1 alpha:1.0];
    } else if ([m.type isEqualToString:@"Passive"]) {
        cell.textLabel.textColor = [UIColor colorWithRed:0.1 green:0.6 blue:0.2 alpha:1.0];
    } else {
        cell.textLabel.textColor = [UIColor colorWithRed:0.8 green:0.5 blue:0.1 alpha:1.0];
    }
    cell.textLabel.font = [UIFont boldSystemFontOfSize:15.0];
    
    cell.detailTextLabel.numberOfLines = 2;
    cell.detailTextLabel.font = [UIFont systemFontOfSize:12.0];
    cell.detailTextLabel.text = [NSString stringWithFormat:@"HP: %@ | Atk: %@\nDrops: %@ | %@", m.health, m.attack, m.drops, m.behavior];
    
    return cell;
}

#pragma mark - Search Bar Delegate

- (void)searchBar:(UISearchBar *)searchBar textDidChange:(NSString *)searchText {
    _displayedMobs = [[CGDatabase sharedDatabase] filterMobsWithQuery:searchText];
    [_tableView reloadData];
}

- (void)searchBarSearchButtonClicked:(UISearchBar *)searchBar {
    [searchBar resignFirstResponder];
}

@end
