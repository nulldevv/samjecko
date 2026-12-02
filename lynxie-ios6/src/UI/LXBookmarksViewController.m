#import "LXBookmarksViewController.h"
#import "LXBookmarks.h"
#import "LXHistory.h"
#import "LXCommon.h"

@interface LXBookmarksViewController () <UITableViewDataSource, UITableViewDelegate, UIActionSheetDelegate> {
    UISegmentedControl *_segmentedControl;
    UITableView *_tableView;
    NSInteger _currentTab;
}
@end

@implementation LXBookmarksViewController

- (instancetype)initWithInitialTab:(NSInteger)initialTab
{
    self = [super init];
    if (self) {
        _currentTab = initialTab;
    }
    return self;
}

- (void)viewDidLoad
{
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor whiteColor];

    NSArray *items = @[L(@"BOOKMARKS"), L(@"HISTORY"), L(@"OFFLINE_PAGES")];
    _segmentedControl = [[UISegmentedControl alloc] initWithItems:items];
    _segmentedControl.segmentedControlStyle = UISegmentedControlStyleBar;
    _segmentedControl.selectedSegmentIndex = _currentTab;
    [_segmentedControl addTarget:self action:@selector(segmentChanged:) forControlEvents:UIControlEventValueChanged];
    self.navigationItem.titleView = _segmentedControl;

    self.navigationItem.leftBarButtonItem = self.editButtonItem;
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:L(@"DONE")
                                                                              style:UIBarButtonItemStyleDone
                                                                             target:self
                                                                             action:@selector(dismissAction)];

    _tableView = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStylePlain];
    _tableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _tableView.dataSource = self;
    _tableView.delegate = self;
    [self.view addSubview:_tableView];

    [self updateToolbar];
}

- (void)setEditing:(BOOL)editing animated:(BOOL)animated
{
    [super setEditing:editing animated:animated];
    [_tableView setEditing:editing animated:animated];
}

- (void)updateToolbar
{
    if (_currentTab == 1) { // History tab
        self.navigationController.toolbarHidden = NO;
        UIBarButtonItem *flex = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemFlexibleSpace target:nil action:nil];
        UIBarButtonItem *clearItem = [[UIBarButtonItem alloc] initWithTitle:L(@"CLEAR_HISTORY")
                                                                      style:UIBarButtonItemStyleBordered
                                                                     target:self
                                                                     action:@selector(confirmClearHistory)];
        clearItem.tintColor = [UIColor colorWithRed:0.8 green:0.2 blue:0.2 alpha:1.0];
        self.toolbarItems = @[flex, clearItem];
    } else {
        self.navigationController.toolbarHidden = YES;
        self.toolbarItems = nil;
    }
}

- (void)segmentChanged:(UISegmentedControl *)sender
{
    _currentTab = sender.selectedSegmentIndex;
    [self setEditing:NO animated:NO];
    [self updateToolbar];
    [_tableView reloadData];
}

- (void)dismissAction
{
    [self dismissViewControllerAnimated:YES completion:NULL];
}

- (void)confirmClearHistory
{
    UIActionSheet *sheet = [[UIActionSheet alloc] initWithTitle:L(@"CONFIRM_CLEAR_HISTORY")
                                                       delegate:self
                                              cancelButtonTitle:L(@"CANCEL")
                                         destructiveButtonTitle:L(@"CLEAR")
                                              otherButtonTitles:nil];
    [sheet showInView:self.view];
}

- (void)actionSheet:(UIActionSheet *)actionSheet clickedButtonAtIndex:(NSInteger)buttonIndex
{
    if (buttonIndex == actionSheet.destructiveButtonIndex) {
        [[LXHistory sharedHistory] clearHistory];
        [_tableView reloadData];
    }
}

#pragma mark - UITableViewDataSource

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section
{
    if (_currentTab == 0) {
        return [LXBookmarks sharedBookmarks].bookmarks.count;
    } else if (_currentTab == 1) {
        return [LXHistory sharedHistory].items.count;
    } else {
        return [LXBookmarks sharedBookmarks].offlinePages.count;
    }
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath
{
    static NSString *CellId = @"LXBookmarkCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:CellId];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:CellId];
        cell.textLabel.font = [UIFont boldSystemFontOfSize:15];
        cell.detailTextLabel.font = [UIFont systemFontOfSize:12];
        cell.detailTextLabel.textColor = [UIColor grayColor];
    }

    LXBookmarkItem *item = nil;
    if (_currentTab == 0) {
        item = [LXBookmarks sharedBookmarks].bookmarks[indexPath.row];
    } else if (_currentTab == 1) {
        item = [LXHistory sharedHistory].items[indexPath.row];
    } else {
        item = [LXBookmarks sharedBookmarks].offlinePages[indexPath.row];
    }

    cell.textLabel.text = item.title;
    cell.detailTextLabel.text = item.urlString;
    return cell;
}

- (BOOL)tableView:(UITableView *)tableView canEditRowAtIndexPath:(NSIndexPath *)indexPath
{
    return YES;
}

- (void)tableView:(UITableView *)tableView commitEditingStyle:(UITableViewCellEditingStyle)editingStyle forRowAtIndexPath:(NSIndexPath *)indexPath
{
    if (editingStyle == UITableViewCellEditingStyleDelete) {
        if (_currentTab == 0) {
            [[LXBookmarks sharedBookmarks] removeBookmarkAtIndex:indexPath.row];
        } else if (_currentTab == 1) {
            [[LXHistory sharedHistory] removeItemAtIndex:indexPath.row];
        } else {
            [[LXBookmarks sharedBookmarks] removeOfflinePageAtIndex:indexPath.row];
        }
        [tableView deleteRowsAtIndexPaths:@[indexPath] withRowAnimation:UITableViewRowAnimationAutomatic];
    }
}

#pragma mark - UITableViewDelegate

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath
{
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    LXBookmarkItem *item = nil;
    if (_currentTab == 0) {
        item = [LXBookmarks sharedBookmarks].bookmarks[indexPath.row];
    } else if (_currentTab == 1) {
        item = [LXHistory sharedHistory].items[indexPath.row];
    } else {
        item = [LXBookmarks sharedBookmarks].offlinePages[indexPath.row];
    }

    if ([self.delegate respondsToSelector:@selector(bookmarksDidSelectURLString:isOffline:offlineID:)]) {
        [self.delegate bookmarksDidSelectURLString:item.urlString isOffline:item.isOffline offlineID:item.offlineID];
    }
    [self dismissViewControllerAnimated:YES completion:NULL];
}

@end
