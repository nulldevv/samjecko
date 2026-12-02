#import "CGBrewingViewController.h"
#import "CGDatabase.h"

@interface CGBrewingViewController () {
    UITableView *_tableView;
}
@end

@implementation CGBrewingViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = [[NSBundle mainBundle] localizedStringForKey:@"TAB_BREWING" value:@"" table:nil];
    
    _tableView = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStyleGrouped];
    _tableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _tableView.dataSource = self;
    _tableView.delegate = self;
    [self.view addSubview:_tableView];
}

#pragma mark - Table View Data Source

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return 2;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (section == 0) return 1; // Header guide note
    return [CGDatabase sharedDatabase].brewing.count;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    if (section == 0) return [[NSBundle mainBundle] localizedStringForKey:@"POTION_BREWING" value:@"" table:nil];
    return @"Potions Recipes";
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath {
    if (indexPath.section == 0) return 50.0;
    return 66.0;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *CellId = @"BrewCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:CellId];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:CellId];
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
    }
    
    if (indexPath.section == 0) {
        cell.textLabel.text = [[NSBundle mainBundle] localizedStringForKey:@"BASE_POTION" value:@"" table:nil];
        cell.textLabel.font = [UIFont boldSystemFontOfSize:13.0];
        cell.textLabel.textColor = [UIColor colorWithRed:0.6 green:0.2 blue:0.8 alpha:1.0];
        cell.detailTextLabel.text = @"Gunpowder makes any potion a Splash Potion";
        cell.detailTextLabel.font = [UIFont systemFontOfSize:11.0];
    } else {
        CGBrewingRecipe *b = [CGDatabase sharedDatabase].brewing[indexPath.row];
        cell.textLabel.text = b.name;
        cell.textLabel.font = [UIFont boldSystemFontOfSize:15.0];
        cell.detailTextLabel.numberOfLines = 2;
        cell.detailTextLabel.font = [UIFont systemFontOfSize:12.0];
        cell.detailTextLabel.text = [NSString stringWithFormat:@"Ingredient: %@ + %@\nEffect: %@ (%@)", b.ingredient, b.basePotion, b.effect, b.modifier];
    }
    
    return cell;
}

@end
