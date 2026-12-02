#import "AUSettingsViewController.h"
#import "AUSettings.h"
#import "AUAccountStore.h"
#import "AUTheme.h"
#import "AUExportViewController.h"
#import "AUImportViewController.h"
#import "AUCompatibility.h"

@interface AUSettingsViewController ()

@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) UISwitch *hideCodesSwitch;
@property (nonatomic, strong) UISwitch *tapToCopySwitch;
@property (nonatomic, strong) UISwitch *soundSwitch;
@property (nonatomic, strong) UISwitch *darkThemeSwitch;
@property (nonatomic, strong) UILabel *offsetLabel;

@end

@implementation AUSettingsViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    AUDisableExtendedLayout(self);
    
    self.title = NSLocalizedString(@"Settings", @"Title");
    self.view.backgroundColor = [[AUTheme sharedTheme] backgroundColor];
    
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:NSLocalizedString(@"Done", @"Done")
                                                                              style:UIBarButtonItemStyleDone
                                                                             target:self
                                                                             action:@selector(doneTapped:)];
    
    _tableView = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStyleGrouped];
    _tableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _tableView.dataSource = self;
    _tableView.delegate = self;
    _tableView.backgroundColor = [[AUTheme sharedTheme] backgroundColor];
    _tableView.separatorColor = [[AUTheme sharedTheme] separatorColor];
    
    [self setupSwitches];
    [self.view addSubview:_tableView];
    [self applyTheme];
}

- (void)applyTheme {
    AUTheme *th = [AUTheme sharedTheme];
    self.view.backgroundColor = [th backgroundColor];
    _tableView.backgroundColor = [th backgroundColor];
    _tableView.separatorColor = [th separatorColor];
    self.navigationController.navigationBar.tintColor = [th navBarTintColor];
    [_tableView reloadData];
}

- (void)setupSwitches {
    AUSettings *s = [AUSettings sharedSettings];
    
    _hideCodesSwitch = [[UISwitch alloc] init];
    _hideCodesSwitch.on = s.hideCodesByDefault;
    [_hideCodesSwitch addTarget:self action:@selector(switchChanged:) forControlEvents:UIControlEventValueChanged];
    
    _tapToCopySwitch = [[UISwitch alloc] init];
    _tapToCopySwitch.on = s.tapToCopy;
    [_tapToCopySwitch addTarget:self action:@selector(switchChanged:) forControlEvents:UIControlEventValueChanged];
    
    _soundSwitch = [[UISwitch alloc] init];
    _soundSwitch.on = s.soundEffectsEnabled;
    [_soundSwitch addTarget:self action:@selector(switchChanged:) forControlEvents:UIControlEventValueChanged];
    
    _darkThemeSwitch = [[UISwitch alloc] init];
    _darkThemeSwitch.on = s.darkTheme;
    [_darkThemeSwitch addTarget:self action:@selector(switchChanged:) forControlEvents:UIControlEventValueChanged];
}

#pragma mark - Table View Data Source & Delegate

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return 5;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (section == 0) return 2; // Time Drift Offset, Adjustment Controls
    if (section == 1) return 4; // Hide Codes, Tap to Copy, Sound, Dark Theme
    if (section == 2) return 2; // Export, Import
    if (section == 3) return 2; // Offline Status, Version
    if (section == 4) return 1; // Clear All Data
    return 0;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    if (section == 0) return NSLocalizedString(@"Time Drift & Synchronization", @"Section");
    if (section == 1) return NSLocalizedString(@"Preferences", @"Section");
    if (section == 2) return NSLocalizedString(@"Backup & Data Transfer", @"Section");
    if (section == 3) return NSLocalizedString(@"Security & System", @"Section");
    if (section == 4) return NSLocalizedString(@"Danger Zone", @"Section");
    return nil;
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    if (section == 0) {
        return NSLocalizedString(@"Older devices with dead backup batteries or unsynced RTC clocks can use this offset to ensure valid OTP codes without needing an internet connection.", @"Footer");
    }
    if (section == 3) {
        return NSLocalizedString(@"Full Offline: Authenticator does not use any internet connections or network sockets. All account keys and metadata remain strictly on this device.", @"Footer");
    }
    return nil;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *cellId = @"AUSettingCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:cellId];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:cellId];
    }
    
    cell.accessoryView = nil;
    cell.selectionStyle = UITableViewCellSelectionStyleNone;
    cell.backgroundColor = [[AUTheme sharedTheme] cellBackgroundColor];
    cell.contentView.backgroundColor = [[AUTheme sharedTheme] cellBackgroundColor];
    cell.textLabel.textColor = [[AUTheme sharedTheme] primaryTextColor];
    cell.textLabel.shadowColor = [[AUTheme sharedTheme] textShadowColor];
    cell.textLabel.shadowOffset = [[AUTheme sharedTheme] textShadowOffset];
    cell.detailTextLabel.textColor = [[AUTheme sharedTheme] secondaryTextColor];
    cell.detailTextLabel.shadowColor = [[AUTheme sharedTheme] textShadowColor];
    cell.detailTextLabel.shadowOffset = [[AUTheme sharedTheme] textShadowOffset];
    
    if (indexPath.section == 0) {
        if (indexPath.row == 0) {
            cell.textLabel.text = NSLocalizedString(@"Clock Offset", @"Row");
            NSInteger off = [AUSettings sharedSettings].timeOffset;
            cell.detailTextLabel.text = (off >= 0) ? [NSString stringWithFormat:@"+%ld s", (long)off] : [NSString stringWithFormat:@"%ld s", (long)off];
            cell.detailTextLabel.textColor = [[AUTheme sharedTheme] codeTextColor];
            cell.detailTextLabel.font = [UIFont boldSystemFontOfSize:16.0f];
        } else if (indexPath.row == 1) {
            // Control buttons row: -5s, -1s, Reset, +1s, +5s
            for (UIView *v in cell.contentView.subviews) {
                if (v != cell.textLabel) [v removeFromSuperview];
            }
            cell.textLabel.text = @"";
            
            CGFloat btnW = (cell.contentView.bounds.size.width - 40) / 5.0f;
            NSArray *titles = @[@"-5s", @"-1s", @"0s", @"+1s", @"+5s"];
            for (int i = 0; i < 5; i++) {
                UIButton *b = [UIButton buttonWithType:UIButtonTypeRoundedRect];
                b.frame = CGRectMake(10 + i * (btnW + 5), 6, btnW, 32);
                b.autoresizingMask = UIViewAutoresizingFlexibleWidth;
                [b setTitle:titles[i] forState:UIControlStateNormal];
                b.tag = i;
                [b addTarget:self action:@selector(offsetButtonTapped:) forControlEvents:UIControlEventTouchUpInside];
                [cell.contentView addSubview:b];
            }
        }
    } else if (indexPath.section == 1) {
        if (indexPath.row == 0) {
            cell.textLabel.text = NSLocalizedString(@"Hide Codes by Default", @"Row");
            cell.accessoryView = _hideCodesSwitch;
        } else if (indexPath.row == 1) {
            cell.textLabel.text = NSLocalizedString(@"Tap Code to Copy", @"Row");
            cell.accessoryView = _tapToCopySwitch;
        } else if (indexPath.row == 2) {
            cell.textLabel.text = NSLocalizedString(@"Sound Effects", @"Row");
            cell.accessoryView = _soundSwitch;
        } else if (indexPath.row == 3) {
            cell.textLabel.text = NSLocalizedString(@"Dark Theme", @"Row");
            cell.accessoryView = _darkThemeSwitch;
        }
    } else if (indexPath.section == 2) {
        cell.selectionStyle = UITableViewCellSelectionStyleBlue;
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        if (indexPath.row == 0) {
            cell.textLabel.text = NSLocalizedString(@"Export Accounts (Google / JSON / URI)", @"Row");
            cell.detailTextLabel.text = @"";
        } else if (indexPath.row == 1) {
            cell.textLabel.text = NSLocalizedString(@"Import Accounts (Text / Files)", @"Row");
            cell.detailTextLabel.text = @"";
        }
    } else if (indexPath.section == 3) {
        if (indexPath.row == 0) {
            cell.textLabel.text = NSLocalizedString(@"Network Mode", @"Row");
            cell.detailTextLabel.text = NSLocalizedString(@"100% Offline (Secure)", @"Status");
            cell.detailTextLabel.textColor = [UIColor colorWithRed:0.1 green:0.6 blue:0.25 alpha:1.0];
            cell.detailTextLabel.font = [UIFont boldSystemFontOfSize:14.0f];
        } else if (indexPath.row == 1) {
            cell.textLabel.text = NSLocalizedString(@"Compatibility", @"Row");
            cell.detailTextLabel.text = @"iOS 5.0 - 10.3 (Universal)";
        }
    } else if (indexPath.section == 4) {
        cell.selectionStyle = UITableViewCellSelectionStyleBlue;
        cell.textLabel.text = NSLocalizedString(@"Delete All Accounts", @"Row");
        cell.textLabel.textColor = [UIColor redColor];
        cell.detailTextLabel.text = @"";
    }
    
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    
    if (indexPath.section == 2) {
        if (indexPath.row == 0) {
            AUExportViewController *exportVC = [[AUExportViewController alloc] init];
            UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:exportVC];
            if (UI_USER_INTERFACE_IDIOM() == UIUserInterfaceIdiomPad) {
                nav.modalPresentationStyle = UIModalPresentationFormSheet;
            }
            [self presentViewController:nav animated:YES completion:nil];
        } else if (indexPath.row == 1) {
            AUImportViewController *importVC = [[AUImportViewController alloc] init];
            UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:importVC];
            if (UI_USER_INTERFACE_IDIOM() == UIUserInterfaceIdiomPad) {
                nav.modalPresentationStyle = UIModalPresentationFormSheet;
            }
            [self presentViewController:nav animated:YES completion:nil];
        }
    } else if (indexPath.section == 4) {
        [self confirmClearAll];
    }
}

#pragma mark - Actions

- (void)offsetButtonTapped:(UIButton *)sender {
    AUSettings *s = [AUSettings sharedSettings];
    NSInteger d = 0;
    if (sender.tag == 0) d = -5;
    else if (sender.tag == 1) d = -1;
    else if (sender.tag == 2) s.timeOffset = 0;
    else if (sender.tag == 3) d = +1;
    else if (sender.tag == 4) d = +5;
    
    if (sender.tag != 2) {
        s.timeOffset += d;
    }
    [s save];
    [_tableView reloadRowsAtIndexPaths:@[[NSIndexPath indexPathForRow:0 inSection:0]] withRowAnimation:UITableViewRowAnimationNone];
}

- (void)switchChanged:(UISwitch *)sender {
    AUSettings *s = [AUSettings sharedSettings];
    s.hideCodesByDefault = _hideCodesSwitch.on;
    s.tapToCopy = _tapToCopySwitch.on;
    s.soundEffectsEnabled = _soundSwitch.on;
    s.darkTheme = _darkThemeSwitch.on;
    [s save];
    [self applyTheme];
}

- (void)confirmClearAll {
    UIActionSheet *sheet = [[UIActionSheet alloc] initWithTitle:NSLocalizedString(@"WARNING: This will permanently delete all 2FA accounts stored on this device. Make sure you have exported a backup first!", @"Clear alert")
                                                       delegate:self
                                              cancelButtonTitle:NSLocalizedString(@"Cancel", @"Cancel")
                                         destructiveButtonTitle:NSLocalizedString(@"Delete All Accounts", @"Delete")
                                              otherButtonTitles:nil];
    sheet.actionSheetStyle = UIActionSheetStyleBlackTranslucent;
    CGRect rowRect = [self.tableView rectForRowAtIndexPath:[NSIndexPath indexPathForRow:0 inSection:4]];
    AUShowActionSheet(sheet, self.view, nil, rowRect);
}

- (void)actionSheet:(UIActionSheet *)actionSheet clickedButtonAtIndex:(NSInteger)buttonIndex {
    if (buttonIndex == actionSheet.destructiveButtonIndex) {
        [[AUAccountStore sharedStore] clearAllAccounts];
        [self doneTapped:nil];
    }
}

- (void)doneTapped:(id)sender {
    [self dismissViewControllerAnimated:YES completion:nil];
}

@end
