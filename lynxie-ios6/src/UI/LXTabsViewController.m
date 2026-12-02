#import "LXTabsViewController.h"
#import "LXCommon.h"

@interface LXTabsViewController () <UITableViewDataSource, UITableViewDelegate> {
    NSMutableArray *_tabsList;
    NSUInteger _activeIndex;
    UITableView *_tableView;
}
@end

@implementation LXTabsViewController

- (instancetype)initWithTabs:(NSArray *)tabs activeIndex:(NSUInteger)activeIndex
{
    self = [super init];
    if (self) {
        _tabsList = [tabs mutableCopy] ?: [NSMutableArray array];
        _activeIndex = activeIndex;
        self.title = L(@"TABS");
    }
    return self;
}

- (void)viewDidLoad
{
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor whiteColor];

    self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:L(@"NEW_TAB")
                                                                             style:UIBarButtonItemStyleBordered
                                                                            target:self
                                                                            action:@selector(newTabAction)];

    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:L(@"DONE")
                                                                              style:UIBarButtonItemStyleDone
                                                                             target:self
                                                                             action:@selector(dismissAction)];

    _tableView = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStylePlain];
    _tableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _tableView.dataSource = self;
    _tableView.delegate = self;
    [self.view addSubview:_tableView];
}

- (void)newTabAction
{
    if ([self.delegate respondsToSelector:@selector(tabsDidCreateNewTab)]) {
        [self.delegate tabsDidCreateNewTab];
    }
    [self dismissViewControllerAnimated:YES completion:NULL];
}

- (void)dismissAction
{
    [self dismissViewControllerAnimated:YES completion:NULL];
}

#pragma mark - UITableViewDataSource

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section
{
    return _tabsList.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath
{
    static NSString *CellId = @"LXTabCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:CellId];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:CellId];
        cell.textLabel.font = [UIFont boldSystemFontOfSize:15];
        cell.detailTextLabel.font = [UIFont systemFontOfSize:12];
        cell.detailTextLabel.textColor = [UIColor grayColor];
    }

    LXTab *tab = _tabsList[indexPath.row];
    cell.textLabel.text = tab.title.length > 0 ? tab.title : @"(Nový panel)";
    cell.detailTextLabel.text = tab.currentURL ? tab.currentURL.absoluteString : @"";

    if (indexPath.row == _activeIndex) {
        cell.accessoryType = UITableViewCellAccessoryCheckmark;
    } else {
        cell.accessoryType = UITableViewCellAccessoryNone;
    }
    return cell;
}

- (BOOL)tableView:(UITableView *)tableView canEditRowAtIndexPath:(NSIndexPath *)indexPath
{
    // Can only delete if there's more than 1 tab
    return _tabsList.count > 1;
}

- (void)tableView:(UITableView *)tableView commitEditingStyle:(UITableViewCellEditingStyle)editingStyle forRowAtIndexPath:(NSIndexPath *)indexPath
{
    if (editingStyle == UITableViewCellEditingStyleDelete) {
        NSUInteger closedIndex = indexPath.row;
        [_tabsList removeObjectAtIndex:closedIndex];
        if ([self.delegate respondsToSelector:@selector(tabsDidCloseTabIndex:)]) {
            [self.delegate tabsDidCloseTabIndex:closedIndex];
        }
        if (_activeIndex >= _tabsList.count) {
            _activeIndex = _tabsList.count - 1;
        }
        [tableView deleteRowsAtIndexPaths:@[indexPath] withRowAnimation:UITableViewRowAnimationAutomatic];
        [tableView reloadData];
    }
}

#pragma mark - UITableViewDelegate

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath
{
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if ([self.delegate respondsToSelector:@selector(tabsDidSelectTabIndex:)]) {
        [self.delegate tabsDidSelectTabIndex:indexPath.row];
    }
    [self dismissViewControllerAnimated:YES completion:NULL];
}

@end
