#import "AUAccountListViewController.h"
#import "AUAccountCell.h"
#import "AUAccountStore.h"
#import "AUSettings.h"
#import "AUTheme.h"
#import "AUHUDView.h"
#import "AUCompatibility.h"
#import "AUAddAccountViewController.h"
#import "AUScanQRViewController.h"
#import "AUImportViewController.h"
#import "AUDetailViewController.h"
#import "AUSettingsViewController.h"
#import "AUURIParser.h"
#import "AUCommon.h"
#import <AudioToolbox/AudioToolbox.h>

@interface AUAccountListViewController () <AUAccountCellDelegate>

@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) UISearchBar *searchBar;
@property (nonatomic, strong) UIView *emptyStateView;
@property (nonatomic, strong) NSTimer *clockTimer;
@property (nonatomic, strong) NSArray<AUAccount *> *filteredAccounts;
@property (nonatomic, copy) NSString *searchQuery;

@end

@implementation AUAccountListViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    AUDisableExtendedLayout(self);
    
    self.title = NSLocalizedString(@"Authenticator", @"App Title");
    self.view.backgroundColor = [[AUTheme sharedTheme] backgroundColor];
    
    // Navigation bar items
    self.navigationItem.leftBarButtonItem = self.editButtonItem;
    
    UIBarButtonItem *addBtn = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemAdd
                                                                            target:self
                                                                            action:@selector(addTapped:)];
    
    UIBarButtonItem *gearBtn = [[UIBarButtonItem alloc] initWithTitle:NSLocalizedString(@"Settings", @"Settings")
                                                                style:UIBarButtonItemStyleBordered
                                                               target:self
                                                               action:@selector(settingsTapped:)];
    
    self.navigationItem.rightBarButtonItems = @[addBtn, gearBtn];
    
    // Search Bar
    _searchBar = [[UISearchBar alloc] initWithFrame:CGRectMake(0, 0, self.view.bounds.size.width, 44)];
    _searchBar.delegate = self;
    _searchBar.placeholder = NSLocalizedString(@"Search accounts...", @"Search placeholder");
    _searchBar.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    _searchBar.tintColor = [[AUTheme sharedTheme] navBarTintColor];
    
    // Table View
    _tableView = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStylePlain];
    _tableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _tableView.dataSource = self;
    _tableView.delegate = self;
    _tableView.rowHeight = [AUAccountCell rowHeight];
    _tableView.tableHeaderView = _searchBar;
    [self.view addSubview:_tableView];
    
    // Empty State View
    [self setupEmptyStateView];
    
    // Notifications
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(storeChanged:)
                                                 name:AUAccountStoreDidChangeNotification
                                               object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(applyTheme)
                                                 name:AUThemeDidChangeNotification
                                               object:nil];
    
    [self applyTheme];
    [self reloadAccounts];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self startTimer];
    [self reloadAccounts];
}

- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    [self stopTimer];
}

- (void)dealloc {
    [self stopTimer];
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)applyTheme {
    AUTheme *th = [AUTheme sharedTheme];
    self.view.backgroundColor = [th backgroundColor];
    _tableView.backgroundColor = [th tableBackgroundColor];
    _tableView.separatorColor = [th separatorColor];
    _searchBar.tintColor = [th navBarTintColor];
    _searchBar.barStyle = th.isDark ? UIBarStyleBlack : UIBarStyleDefault;
    self.navigationController.navigationBar.tintColor = [th navBarTintColor];
    [_tableView reloadData];
}

#pragma mark - Timer

- (void)startTimer {
    [self stopTimer];
    _clockTimer = [NSTimer timerWithTimeInterval:1.0
                                         target:self
                                       selector:@selector(timerTick:)
                                       userInfo:nil
                                        repeats:YES];
    [[NSRunLoop mainRunLoop] addTimer:_clockTimer forMode:NSRunLoopCommonModes];
}

- (void)stopTimer {
    if (_clockTimer) {
        [_clockTimer invalidate];
        _clockTimer = nil;
    }
}

- (void)timerTick:(NSTimer *)timer {
    NSInteger offset = [AUSettings sharedSettings].timeOffset;
    NSArray *visibleCells = [self.tableView visibleCells];
    for (UITableViewCell *c in visibleCells) {
        if ([c isKindOfClass:[AUAccountCell class]]) {
            [(AUAccountCell *)c updateTimerWithTimeOffset:offset];
        }
    }
}

#pragma mark - Data Loading & Filtering

- (void)storeChanged:(NSNotification *)note {
    [self reloadAccounts];
}

- (void)reloadAccounts {
    NSArray *all = [[AUAccountStore sharedStore] accounts];
    if (self.searchQuery.length > 0) {
        NSString *q = [self.searchQuery lowercaseString];
        NSPredicate *pred = [NSPredicate predicateWithBlock:^BOOL(AUAccount *acc, NSDictionary *bindings) {
            return ([acc.displayName.lowercaseString rangeOfString:q].location != NSNotFound ||
                    [acc.name.lowercaseString rangeOfString:q].location != NSNotFound);
        }];
        _filteredAccounts = [all filteredArrayUsingPredicate:pred];
    } else {
        _filteredAccounts = all;
    }
    
    [self.tableView reloadData];
    [self updateEmptyState];
}

- (void)setupEmptyStateView {
    _emptyStateView = [[UIView alloc] initWithFrame:self.view.bounds];
    _emptyStateView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _emptyStateView.backgroundColor = [[AUTheme sharedTheme] backgroundColor];
    _emptyStateView.hidden = YES;
    
    UIView *card = [[UIView alloc] initWithFrame:CGRectMake(20, 40, self.view.bounds.size.width - 40, 240)];
    card.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    card.backgroundColor = [[AUTheme sharedTheme] cardBackgroundColor];
    card.layer.cornerRadius = 10.0f;
    card.layer.borderWidth = 1.0f;
    card.layer.borderColor = [[AUTheme sharedTheme] separatorColor].CGColor;
    
    UILabel *titleLbl = [[UILabel alloc] initWithFrame:CGRectMake(15, 20, card.bounds.size.width - 30, 26)];
    titleLbl.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    titleLbl.text = NSLocalizedString(@"No Accounts Yet", @"Empty state title");
    titleLbl.font = [UIFont boldSystemFontOfSize:18.0f];
    titleLbl.textColor = [[AUTheme sharedTheme] primaryTextColor];
    titleLbl.textAlignment = UITextAlignmentCenter;
    [card addSubview:titleLbl];
    
    UILabel *descLbl = [[UILabel alloc] initWithFrame:CGRectMake(15, 50, card.bounds.size.width - 30, 60)];
    descLbl.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    descLbl.text = NSLocalizedString(@"Add your first two-factor authentication account by scanning a QR code, pasting a key, or importing your Google Authenticator backup.", @"Empty state description");
    descLbl.font = [UIFont systemFontOfSize:13.0f];
    descLbl.textColor = [[AUTheme sharedTheme] secondaryTextColor];
    descLbl.textAlignment = UITextAlignmentCenter;
    descLbl.numberOfLines = 0;
    [card addSubview:descLbl];
    
    UIButton *addBtn = [[AUTheme sharedTheme] glossyButtonWithTitle:NSLocalizedString(@"+ Add Account", @"Empty state add button")
                                                              color:[[AUTheme sharedTheme] navBarTintColor]
                                                              frame:CGRectMake(25, 125, card.bounds.size.width - 50, 40)
                                                             target:self
                                                             action:@selector(addManualTapped:)];
    [card addSubview:addBtn];
    
    UIButton *importBtn = [[AUTheme sharedTheme] glossyButtonWithTitle:NSLocalizedString(@"Import Accounts / Backup", @"Empty state import button")
                                                                 color:[UIColor colorWithRed:0.25 green:0.55 blue:0.35 alpha:1.0]
                                                                 frame:CGRectMake(25, 175, card.bounds.size.width - 50, 40)
                                                                target:self
                                                                action:@selector(importTapped:)];
    [card addSubview:importBtn];
    
    [_emptyStateView addSubview:card];
    [self.view addSubview:_emptyStateView];
}

- (void)updateEmptyState {
    BOOL isEmpty = ([[AUAccountStore sharedStore] accounts].count == 0);
    _emptyStateView.hidden = !isEmpty;
    _tableView.hidden = isEmpty;
}

#pragma mark - Actions

- (void)setEditing:(BOOL)editing animated:(BOOL)animated {
    [super setEditing:editing animated:animated];
    [self.tableView setEditing:editing animated:animated];
}

- (void)presentModalNavigationController:(UIViewController *)rootVC {
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:rootVC];
    if (UI_USER_INTERFACE_IDIOM() == UIUserInterfaceIdiomPad) {
        nav.modalPresentationStyle = UIModalPresentationFormSheet;
    }
    [self presentViewController:nav animated:YES completion:nil];
}

- (void)addTapped:(id)sender {
    UIActionSheet *sheet = [[UIActionSheet alloc] initWithTitle:NSLocalizedString(@"Add New Account", @"Action sheet title")
                                                       delegate:self
                                              cancelButtonTitle:NSLocalizedString(@"Cancel", @"Cancel button")
                                         destructiveButtonTitle:nil
                                              otherButtonTitles:
                            NSLocalizedString(@"Scan QR Code", @"Action sheet scan"),
                            NSLocalizedString(@"Paste from Clipboard", @"Action sheet paste"),
                            NSLocalizedString(@"Enter Key Manually", @"Action sheet manual"),
                            NSLocalizedString(@"Import from Backup / File", @"Action sheet import"),
                            nil];
    sheet.actionSheetStyle = UIActionSheetStyleBlackTranslucent;
    UIBarButtonItem *barItem = [sender isKindOfClass:[UIBarButtonItem class]] ? (UIBarButtonItem *)sender : nil;
    AUShowActionSheet(sheet, self.view, barItem, CGRectZero);
}

- (void)actionSheet:(UIActionSheet *)actionSheet clickedButtonAtIndex:(NSInteger)buttonIndex {
    if (buttonIndex == 0) { // Scan QR
        AUScanQRViewController *scanVC = [[AUScanQRViewController alloc] init];
        [self presentModalNavigationController:scanVC];
    } else if (buttonIndex == 1) { // Paste Clipboard
        [self pasteFromClipboard];
    } else if (buttonIndex == 2) { // Manual
        AUAddAccountViewController *addVC = [[AUAddAccountViewController alloc] init];
        [self presentModalNavigationController:addVC];
    } else if (buttonIndex == 3) { // Import
        AUImportViewController *importVC = [[AUImportViewController alloc] init];
        [self presentModalNavigationController:importVC];
    }
}

- (void)addManualTapped:(id)sender {
    AUAddAccountViewController *addVC = [[AUAddAccountViewController alloc] init];
    [self presentModalNavigationController:addVC];
}

- (void)importTapped:(id)sender {
    AUImportViewController *importVC = [[AUImportViewController alloc] init];
    [self presentModalNavigationController:importVC];
}

- (void)settingsTapped:(id)sender {
    AUSettingsViewController *settingsVC = [[AUSettingsViewController alloc] init];
    [self presentModalNavigationController:settingsVC];
}

- (void)pasteFromClipboard {
    UIPasteboard *pasteboard = [UIPasteboard generalPasteboard];
    NSString *text = pasteboard.string;
    if (!text || text.length == 0) {
        UIAlertView *alert = [[UIAlertView alloc] initWithTitle:NSLocalizedString(@"Clipboard Empty", @"Alert title")
                                                        message:NSLocalizedString(@"No text found in clipboard. Copy an otpauth:// link, Google Authenticator migration URL, or secret key first.", @"Alert message")
                                                       delegate:nil
                                              cancelButtonTitle:NSLocalizedString(@"OK", @"OK button")
                                              otherButtonTitles:nil];
        [alert show];
        return;
    }
    
    NSError *error = nil;
    NSArray<AUAccount *> *imported = [AUURIParser parseAccountsFromText:text error:&error];
    if (imported.count > 0) {
        NSUInteger count = [[AUAccountStore sharedStore] addAccounts:imported];
        NSString *msg = [NSString stringWithFormat:NSLocalizedString(@"Successfully imported %lu account(s)!", @"Success import message"), (unsigned long)count];
        UIAlertView *alert = [[UIAlertView alloc] initWithTitle:NSLocalizedString(@"Import Complete", @"Alert title")
                                                        message:msg
                                                       delegate:nil
                                              cancelButtonTitle:NSLocalizedString(@"OK", @"OK button")
                                              otherButtonTitles:nil];
        [alert show];
        [self reloadAccounts];
    } else {
        UIAlertView *alert = [[UIAlertView alloc] initWithTitle:NSLocalizedString(@"Import Failed", @"Alert title")
                                                        message:error.localizedDescription ?: NSLocalizedString(@"Could not parse OTP key from clipboard.", @"Error msg")
                                                       delegate:nil
                                              cancelButtonTitle:NSLocalizedString(@"OK", @"OK button")
                                              otherButtonTitles:nil];
        [alert show];
    }
}

#pragma mark - Table View Data Source & Delegate

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return 1;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return _filteredAccounts.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *cellId = @"AUAccountCell";
    AUAccountCell *cell = [tableView dequeueReusableCellWithIdentifier:cellId];
    if (!cell) {
        cell = [[AUAccountCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:cellId];
        cell.delegate = self;
    }
    
    AUAccount *acc = _filteredAccounts[indexPath.row];
    NSInteger offset = [AUSettings sharedSettings].timeOffset;
    BOOL hide = [AUSettings sharedSettings].hideCodesByDefault;
    [cell configureWithAccount:acc timeOffset:offset hideCodes:hide];
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    
    AUAccount *acc = _filteredAccounts[indexPath.row];
    NSInteger offset = [AUSettings sharedSettings].timeOffset;
    NSString *rawCode = [acc currentCodeWithOffset:offset];
    
    // Copy code to pasteboard
    [UIPasteboard generalPasteboard].string = rawCode;
    
    // Play sound feedback if enabled
    if ([AUSettings sharedSettings].soundEffectsEnabled) {
        AudioServicesPlaySystemSound(1104); // subtle UI click
    }
    
    // Show vintage HUD
    [AUHUDView showInView:self.view
                     text:NSLocalizedString(@"Copied!", @"HUD copied text")
                   detail:[acc displayName]];
}

- (void)tableView:(UITableView *)tableView accessoryButtonTappedForRowWithIndexPath:(NSIndexPath *)indexPath {
    AUAccount *acc = _filteredAccounts[indexPath.row];
    AUDetailViewController *detailVC = [[AUDetailViewController alloc] initWithAccount:acc];
    [self.navigationController pushViewController:detailVC animated:YES];
}

- (BOOL)tableView:(UITableView *)tableView canEditRowAtIndexPath:(NSIndexPath *)indexPath {
    return YES;
}

- (void)tableView:(UITableView *)tableView commitEditingStyle:(UITableViewCellEditingStyle)editingStyle forRowAtIndexPath:(NSIndexPath *)indexPath {
    if (editingStyle == UITableViewCellEditingStyleDelete) {
        AUAccount *acc = _filteredAccounts[indexPath.row];
        [[AUAccountStore sharedStore] removeAccount:acc];
        [self reloadAccounts];
    }
}

- (BOOL)tableView:(UITableView *)tableView canMoveRowAtIndexPath:(NSIndexPath *)indexPath {
    return (self.searchQuery.length == 0); // Reordering allowed when not filtering
}

- (void)tableView:(UITableView *)tableView moveRowAtIndexPath:(NSIndexPath *)sourceIndexPath toIndexPath:(NSIndexPath *)destinationIndexPath {
    [[AUAccountStore sharedStore] moveAccountFromIndex:sourceIndexPath.row toIndex:destinationIndexPath.row];
}

#pragma mark - AUAccountCellDelegate

- (void)accountCellDidTapRefreshHOTP:(AUAccountCell *)cell {
    AUAccount *acc = cell.account;
    if (acc.type == AUAccountTypeHOTP) {
        [acc generateNextHOTPCode];
        [[AUAccountStore sharedStore] updateAccount:acc];
        [cell updateTimerWithTimeOffset:[AUSettings sharedSettings].timeOffset];
        
        if ([AUSettings sharedSettings].soundEffectsEnabled) {
            AudioServicesPlaySystemSound(1104);
        }
    }
}

#pragma mark - UISearchBarDelegate

- (void)searchBar:(UISearchBar *)searchBar textDidChange:(NSString *)searchText {
    self.searchQuery = searchText;
    [self reloadAccounts];
}

- (void)searchBarSearchButtonClicked:(UISearchBar *)searchBar {
    [searchBar resignFirstResponder];
}

- (void)searchBarCancelButtonClicked:(UISearchBar *)searchBar {
    searchBar.text = @"";
    self.searchQuery = @"";
    [searchBar resignFirstResponder];
    [self reloadAccounts];
}

@end
