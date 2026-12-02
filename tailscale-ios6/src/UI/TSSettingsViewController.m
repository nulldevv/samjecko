#pragma clang diagnostic ignored "-Wunguarded-availability"
#import "TSSettingsViewController.h"
#import "TSTheme.h"
#import "TSCommon.h"
#import "TSSettings.h"
#import "TSAccount.h"
#import "TSClient.h"
#import "TSLoginViewController.h"

@interface TSSettingsViewController () <UIActionSheetDelegate>
@end

@implementation TSSettingsViewController

- (instancetype)init
{
    self = [super initWithStyle:UITableViewStyleGrouped];
    if (self) {
        self.title = L(@"Settings");
    }
    return self;
}

- (void)viewDidLoad
{
    [super viewDidLoad];
    [self applyTheme];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(applyTheme) name:TSThemeDidChangeNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(onAccountChanged) name:TSAccountDidChangeNotification object:nil];
}

- (void)applyTheme
{
    TSTheme *theme = [TSTheme shared];
    self.tableView.backgroundColor = [theme tableBackgroundColor];
    self.tableView.separatorColor = [theme separatorColor];
    TSModernStyleNavigationBar(self.navigationController.navigationBar);
    TSModernSetTableViewDark(self.tableView, theme.isDark);
    [self.tableView reloadData];
}

- (void)onAccountChanged
{
    [self.tableView reloadData];
}

#pragma mark - Table View Data Source

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView
{
    return 4;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section
{
    switch (section) {
        case 0: return 4; // Backend, Tailnet, API Key, Switch Account
        case 1: return 2; // Dark Mode Switch, Auto-Refresh
        case 2: return 1; // Clear Cache
        case 3: return 2; // Version, TLS Engine
        default: return 0;
    }
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section
{
    switch (section) {
        case 0: return L(@"Tailscale Account");
        case 1: return L(@"Preferences & Appearance");
        case 2: return L(@"Storage & Cache");
        case 3: return L(@"About");
        default: return nil;
    }
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath
{
    static NSString *CellId = @"TSSettingsCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:CellId];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:CellId];
    }
    cell.accessoryView = nil;
    cell.accessoryType = UITableViewCellAccessoryNone;

    TSTheme *theme = [TSTheme shared];
    cell.backgroundColor = [theme cellBackgroundColor];
    cell.textLabel.textColor = [theme primaryTextColor];
    cell.detailTextLabel.textColor = [theme secondaryTextColor];

    TSAccount *acc = [TSAccount sharedAccount];
    TSSettings *settings = [TSSettings sharedSettings];

    switch (indexPath.section) {
        case 0: {
            if (indexPath.row == 0) {
                cell.textLabel.text = L(@"Service Backend");
                NSString *modeStr = @"Tailscale SaaS";
                if (acc.accountType == TSAccountTypeHeadscale) modeStr = @"Headscale";
                else if (acc.accountType == TSAccountTypeLocalDaemon) modeStr = @"Local Daemon";
                else if (acc.accountType == TSAccountTypeDemo) modeStr = @"Demo Mode";
                cell.detailTextLabel.text = modeStr;
            } else if (indexPath.row == 1) {
                cell.textLabel.text = L(@"Tailnet");
                cell.detailTextLabel.text = acc.tailnet.length ? acc.tailnet : @"-";
            } else if (indexPath.row == 2) {
                cell.textLabel.text = L(@"API Access Key");
                if (acc.apiKey.length > 8) {
                    NSString *masked = [NSString stringWithFormat:@"%@…%@", [acc.apiKey substringToIndex:6], [acc.apiKey substringFromIndex:acc.apiKey.length - 4]];
                    cell.detailTextLabel.text = masked;
                } else {
                    cell.detailTextLabel.text = acc.apiKey.length ? @"••••••••" : L(@"None");
                }
            } else if (indexPath.row == 3) {
                cell.textLabel.text = L(@"Switch / Reconfigure Account");
                cell.textLabel.textColor = [theme accentColor];
                cell.detailTextLabel.text = nil;
            }
            break;
        }
        case 1: {
            if (indexPath.row == 0) {
                cell.textLabel.text = L(@"Dark Appearance");
                UISwitch *sw = [[UISwitch alloc] init];
                sw.on = settings.isDarkMode;
                [sw addTarget:self action:@selector(darkSwitchChanged:) forControlEvents:UIControlEventValueChanged];
                cell.accessoryView = sw;
            } else if (indexPath.row == 1) {
                cell.textLabel.text = L(@"Auto-Refresh Interval");
                cell.detailTextLabel.text = (settings.autoRefreshInterval == 0) ? L(@"Manual only") :
                    [NSString stringWithFormat:@"%ld %@", (long)settings.autoRefreshInterval, L(@"seconds")];
                cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
            }
            break;
        }
        case 2: {
            if (indexPath.row == 0) {
                cell.textLabel.text = L(@"Clear Machine & IP Cache");
                cell.textLabel.textColor = [UIColor redColor];
                cell.detailTextLabel.text = nil;
            }
            break;
        }
        case 3: {
            if (indexPath.row == 0) {
                cell.textLabel.text = L(@"Version");
                cell.detailTextLabel.text = @"0.1.0 (iOS 6 Skeuomorphic)";
            } else if (indexPath.row == 1) {
                cell.textLabel.text = L(@"Cryptography Engine");
                cell.detailTextLabel.text = @"Mbed TLS 3.6.7 (TLS 1.2 AEAD)";
            }
            break;
        }
    }

    return cell;
}

- (void)darkSwitchChanged:(UISwitch *)sender
{
    [[TSTheme shared] setDark:sender.on];
}

#pragma mark - Table View Delegate

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath
{
    [tableView deselectRowAtIndexPath:indexPath animated:YES];

    if (indexPath.section == 0 && indexPath.row == 3) {
        // Reconfigure account
        TSLoginViewController *login = [[TSLoginViewController alloc] init];
        UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:login];
        if (TSIsPad()) {
            nav.modalPresentationStyle = UIModalPresentationFormSheet;
        }
        TSModernSetUp(UIBarStyleBlackOpaque);
        [self presentViewController:nav animated:YES completion:nil];
    } else if (indexPath.section == 1 && indexPath.row == 1) {
        // Refresh interval options
        UIActionSheet *sheet = [[UIActionSheet alloc] initWithTitle:L(@"Select Refresh Interval")
                                                           delegate:self
                                                  cancelButtonTitle:L(@"Cancel")
                                             destructiveButtonTitle:nil
                                                  otherButtonTitles:L(@"Manual (Off)"), @"15 seconds", @"30 seconds", @"60 seconds", nil];
        sheet.tag = 200;
        if (self.tabBarController.tabBar) {
            [sheet showFromTabBar:self.tabBarController.tabBar];
        } else {
            [sheet showInView:self.view];
        }
    } else if (indexPath.section == 2 && indexPath.row == 0) {
        [[TSClient sharedClient] clearCache];
        UIAlertView *alert = [[UIAlertView alloc] initWithTitle:L(@"Cache Cleared")
                                                       message:L(@"All offline node and IP caches have been removed.")
                                                      delegate:nil
                                             cancelButtonTitle:L(@"OK")
                                             otherButtonTitles:nil];
        [alert show];
    }
}

- (void)actionSheet:(UIActionSheet *)actionSheet clickedButtonAtIndex:(NSInteger)buttonIndex
{
    if (actionSheet.tag == 200) {
        if (buttonIndex == 0) [TSSettings sharedSettings].autoRefreshInterval = 0;
        else if (buttonIndex == 1) [TSSettings sharedSettings].autoRefreshInterval = 15;
        else if (buttonIndex == 2) [TSSettings sharedSettings].autoRefreshInterval = 30;
        else if (buttonIndex == 3) [TSSettings sharedSettings].autoRefreshInterval = 60;
        [[TSSettings sharedSettings] save];
        [self.tableView reloadData];
    }
}

@end
