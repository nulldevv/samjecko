#import "AUDetailViewController.h"
#import "AUAccountStore.h"
#import "AUSettings.h"
#import "AUTheme.h"
#import "AUQRHelper.h"
#import "AUHUDView.h"
#import "AUCompatibility.h"
#import <QuartzCore/QuartzCore.h>

@interface AUDetailViewController ()

@property (nonatomic, strong) AUAccount *account;
@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) UIImageView *qrImageView;
@property (nonatomic, strong) UIView *headerView;

@end

@implementation AUDetailViewController

- (instancetype)initWithAccount:(AUAccount *)account {
    self = [super initWithNibName:nil bundle:nil];
    if (self) {
        _account = account;
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    AUDisableExtendedLayout(self);
    
    self.title = self.account.displayName;
    self.view.backgroundColor = [[AUTheme sharedTheme] backgroundColor];
    
    _tableView = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStyleGrouped];
    _tableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _tableView.dataSource = self;
    _tableView.delegate = self;
    _tableView.backgroundColor = [[AUTheme sharedTheme] backgroundColor];
    _tableView.separatorColor = [[AUTheme sharedTheme] separatorColor];
    
    [self setupHeaderView];
    _tableView.tableHeaderView = _headerView;
    
    [self.view addSubview:_tableView];
}

- (void)setupHeaderView {
    CGFloat w = self.view.bounds.size.width;
    _headerView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, w, 270)];
    _headerView.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    
    // QR Code Container Box with iOS 6 beveled card look
    CGFloat qrSize = 180.0f;
    UIView *card = [[UIView alloc] initWithFrame:CGRectMake((w - qrSize - 20) / 2.0f, 15, qrSize + 20, qrSize + 20)];
    card.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin;
    card.backgroundColor = [UIColor whiteColor];
    card.layer.cornerRadius = 8.0f;
    card.layer.borderWidth = 1.0f;
    card.layer.borderColor = [UIColor colorWithWhite:0.7 alpha:1.0].CGColor;
    card.layer.shadowColor = [UIColor blackColor].CGColor;
    card.layer.shadowOffset = CGSizeMake(0, 1);
    card.layer.shadowOpacity = 0.2f;
    card.layer.shadowRadius = 2.0f;
    
    _qrImageView = [[UIImageView alloc] initWithFrame:CGRectMake(10, 10, qrSize, qrSize)];
    _qrImageView.contentMode = UIViewContentModeScaleAspectFit;
    
    NSString *otpUrl = [self.account otpauthURLString];
    _qrImageView.image = [AUQRHelper imageForString:otpUrl targetSize:qrSize];
    
    [card addSubview:_qrImageView];
    [_headerView addSubview:card];
    
    // Hint label below QR code
    UILabel *hintLbl = [[UILabel alloc] initWithFrame:CGRectMake(20, 225, w - 40, 36)];
    hintLbl.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    hintLbl.text = NSLocalizedString(@"Scan this QR code with another device (e.g. Google Authenticator) to transfer this account.", @"QR transfer hint");
    hintLbl.font = [UIFont systemFontOfSize:12.0f];
    hintLbl.textColor = [[AUTheme sharedTheme] secondaryTextColor];
    hintLbl.textAlignment = UITextAlignmentCenter;
    hintLbl.numberOfLines = 2;
    [_headerView addSubview:hintLbl];
}

#pragma mark - Table View Data Source & Delegate

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return 3;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (section == 0) return 4; // Current Code, Name, Issuer, Secret
    if (section == 1) return 4; // Type, Algorithm, Digits, Period / Counter
    if (section == 2) return 3; // Actions: Copy Code, Copy URI, Delete Account
    return 0;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    if (section == 0) return NSLocalizedString(@"Account Information", @"Section title");
    if (section == 1) return NSLocalizedString(@"Technical Parameters", @"Section title");
    if (section == 2) return NSLocalizedString(@"Actions", @"Section title");
    return nil;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *cellId = @"AUDetailCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:cellId];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:cellId];
    }
    
    cell.textLabel.textColor = [[AUTheme sharedTheme] primaryTextColor];
    cell.textLabel.shadowColor = [[AUTheme sharedTheme] textShadowColor];
    cell.textLabel.shadowOffset = [[AUTheme sharedTheme] textShadowOffset];
    cell.detailTextLabel.textColor = [[AUTheme sharedTheme] secondaryTextColor];
    cell.detailTextLabel.shadowColor = [[AUTheme sharedTheme] textShadowColor];
    cell.detailTextLabel.shadowOffset = [[AUTheme sharedTheme] textShadowOffset];
    cell.selectionStyle = UITableViewCellSelectionStyleNone;
    cell.backgroundColor = [[AUTheme sharedTheme] cellBackgroundColor];
    cell.contentView.backgroundColor = [[AUTheme sharedTheme] cellBackgroundColor];
    
    if (indexPath.section == 0) {
        if (indexPath.row == 0) {
            cell.textLabel.text = NSLocalizedString(@"Current Code", @"Field name");
            NSInteger offset = [AUSettings sharedSettings].timeOffset;
            cell.detailTextLabel.text = [self.account formattedCurrentCodeWithOffset:offset];
            cell.detailTextLabel.textColor = [[AUTheme sharedTheme] codeTextColor];
            cell.detailTextLabel.font = [UIFont boldSystemFontOfSize:17.0f];
        } else if (indexPath.row == 1) {
            cell.textLabel.text = NSLocalizedString(@"Issuer", @"Field name");
            cell.detailTextLabel.text = self.account.issuer.length > 0 ? self.account.issuer : @"-";
        } else if (indexPath.row == 2) {
            cell.textLabel.text = NSLocalizedString(@"Account Name", @"Field name");
            cell.detailTextLabel.text = self.account.name.length > 0 ? self.account.name : @"-";
        } else if (indexPath.row == 3) {
            cell.textLabel.text = NSLocalizedString(@"Secret Key", @"Field name");
            cell.detailTextLabel.text = self.account.secret ?: @"-";
            cell.detailTextLabel.font = [UIFont fontWithName:@"Courier" size:13.0f] ?: [UIFont systemFontOfSize:13.0f];
        }
    } else if (indexPath.section == 1) {
        if (indexPath.row == 0) {
            cell.textLabel.text = NSLocalizedString(@"Type", @"Field name");
            cell.detailTextLabel.text = (self.account.type == AUAccountTypeHOTP) ? @"HOTP (Counter)" : @"TOTP (Time)";
        } else if (indexPath.row == 1) {
            cell.textLabel.text = NSLocalizedString(@"Algorithm", @"Field name");
            switch (self.account.algorithm) {
                case AUAlgorithmSHA256: cell.detailTextLabel.text = @"SHA256"; break;
                case AUAlgorithmSHA512: cell.detailTextLabel.text = @"SHA512"; break;
                case AUAlgorithmMD5: cell.detailTextLabel.text = @"MD5"; break;
                default: cell.detailTextLabel.text = @"SHA1"; break;
            }
        } else if (indexPath.row == 2) {
            cell.textLabel.text = NSLocalizedString(@"Digits", @"Field name");
            cell.detailTextLabel.text = [NSString stringWithFormat:@"%lu", (unsigned long)self.account.digits];
        } else if (indexPath.row == 3) {
            if (self.account.type == AUAccountTypeHOTP) {
                cell.textLabel.text = NSLocalizedString(@"Counter", @"Field name");
                cell.detailTextLabel.text = [NSString stringWithFormat:@"%llu", self.account.counter];
            } else {
                cell.textLabel.text = NSLocalizedString(@"Period", @"Field name");
                cell.detailTextLabel.text = [NSString stringWithFormat:@"%lu s", (unsigned long)self.account.period];
            }
        }
    } else if (indexPath.section == 2) {
        cell.selectionStyle = UITableViewCellSelectionStyleBlue;
        if (indexPath.row == 0) {
            cell.textLabel.text = NSLocalizedString(@"Copy Code", @"Button action");
            cell.detailTextLabel.text = @"";
        } else if (indexPath.row == 1) {
            cell.textLabel.text = NSLocalizedString(@"Copy URI Link", @"Button action");
            cell.detailTextLabel.text = @"";
        } else if (indexPath.row == 2) {
            cell.textLabel.text = NSLocalizedString(@"Delete Account", @"Button action");
            cell.textLabel.textColor = [UIColor redColor];
            cell.detailTextLabel.text = @"";
        }
    }
    
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    
    if (indexPath.section == 0 && indexPath.row == 3) {
        // Copy secret key
        [UIPasteboard generalPasteboard].string = self.account.secret;
        [AUHUDView showInView:self.view text:NSLocalizedString(@"Secret Copied", @"HUD text") detail:nil];
    } else if (indexPath.section == 2) {
        if (indexPath.row == 0) {
            NSInteger offset = [AUSettings sharedSettings].timeOffset;
            [UIPasteboard generalPasteboard].string = [self.account currentCodeWithOffset:offset];
            [AUHUDView showInView:self.view text:NSLocalizedString(@"Copied!", @"HUD text") detail:[self.account displayName]];
        } else if (indexPath.row == 1) {
            [UIPasteboard generalPasteboard].string = [self.account otpauthURLString];
            [AUHUDView showInView:self.view text:NSLocalizedString(@"URI Copied", @"HUD text") detail:nil];
        } else if (indexPath.row == 2) {
            [self confirmDelete];
        }
    }
}

- (void)confirmDelete {
    UIActionSheet *sheet = [[UIActionSheet alloc] initWithTitle:NSLocalizedString(@"Are you sure you want to delete this account? You will not be able to generate codes for it.", @"Delete confirmation")
                                                       delegate:self
                                              cancelButtonTitle:NSLocalizedString(@"Cancel", @"Cancel")
                                         destructiveButtonTitle:NSLocalizedString(@"Delete Account", @"Delete")
                                              otherButtonTitles:nil];
    sheet.actionSheetStyle = UIActionSheetStyleBlackTranslucent;
    CGRect rowRect = [self.tableView rectForRowAtIndexPath:[NSIndexPath indexPathForRow:2 inSection:2]];
    AUShowActionSheet(sheet, self.view, nil, rowRect);
}

- (void)actionSheet:(UIActionSheet *)actionSheet clickedButtonAtIndex:(NSInteger)buttonIndex {
    if (buttonIndex == actionSheet.destructiveButtonIndex) {
        [[AUAccountStore sharedStore] removeAccount:self.account];
        [self.navigationController popViewControllerAnimated:YES];
    }
}

@end
