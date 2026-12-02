#import "CGRecipesViewController.h"
#import "CGDatabase.h"
#import "CGRecipeDetailViewController.h"

@interface CGRecipesViewController () {
    UITableView *_tableView;
    UISearchBar *_searchBar;
    NSArray *_displayedRecipes;
}
@end

@implementation CGRecipesViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = [[NSBundle mainBundle] localizedStringForKey:@"TAB_RECIPES" value:@"" table:nil];
    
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
    
    _displayedRecipes = [CGDatabase sharedDatabase].recipes;
}

#pragma mark - Table View Data Source

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return 1;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return _displayedRecipes.count;
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath {
    return 54.0;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *CellId = @"RecipeCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:CellId];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:CellId];
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    }
    
    CGRecipe *r = _displayedRecipes[indexPath.row];
    cell.textLabel.text = r.name;
    cell.textLabel.font = [UIFont boldSystemFontOfSize:16.0];
    cell.detailTextLabel.text = [NSString stringWithFormat:@"[%@] %@", r.category, r.ingredientsSummary];
    cell.detailTextLabel.textColor = [UIColor darkGrayColor];
    
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    [_searchBar resignFirstResponder];
    
    CGRecipe *r = _displayedRecipes[indexPath.row];
    CGRecipeDetailViewController *detailVC = [[CGRecipeDetailViewController alloc] init];
    detailVC.recipe = r;
    [self.navigationController pushViewController:detailVC animated:YES];
}

#pragma mark - Search Bar Delegate

- (void)searchBar:(UISearchBar *)searchBar textDidChange:(NSString *)searchText {
    _displayedRecipes = [[CGDatabase sharedDatabase] filterRecipesWithQuery:searchText];
    [_tableView reloadData];
}

- (void)searchBarSearchButtonClicked:(UISearchBar *)searchBar {
    [searchBar resignFirstResponder];
}

@end
