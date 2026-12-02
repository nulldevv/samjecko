#import "CWSettingsViewController.h"
#import "CWTrack.h"

@interface CWSettingsViewController () {
    UITableView *_tableView;
    UIActivityIndicatorView *_spinner;
}
@end

@implementation CWSettingsViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = NSLocalizedString(@"PROFILE_TITLE", nil);
    self.view.backgroundColor = [UIColor colorWithRed:0.95 green:0.93 blue:0.91 alpha:1.0];
    
    _tableView = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStyleGrouped];
    _tableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _tableView.backgroundColor = [UIColor clearColor];
    _tableView.backgroundView = nil;
    _tableView.dataSource = self;
    _tableView.delegate = self;
    [self.view addSubview:_tableView];
    
    _spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleGray];
    _spinner.center = CGPointMake(self.view.bounds.size.width / 2.0, 160);
    _spinner.hidesWhenStopped = YES;
    [self.view addSubview:_spinner];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [_tableView reloadData];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return 3;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    if (section == 0) return NSLocalizedString(@"SEC_ACCOUNT", nil);
    if (section == 1) return NSLocalizedString(@"SEC_QUALITY", nil);
    return NSLocalizedString(@"SEC_ABOUT", nil);
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (section == 0) return 2;
    if (section == 1) return 2;
    return 2;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *CellId = @"CWSettingsCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:CellId];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:CellId];
    }
    
    CWMusicStore *store = [CWMusicStore sharedStore];
    
    if (indexPath.section == 0) {
        if (indexPath.row == 0) {
            cell.textLabel.text = NSLocalizedString(@"SYNC_USERNAME", nil);
            cell.detailTextLabel.text = store.syncedUsername.length > 0 ? [NSString stringWithFormat:@"@%@", store.syncedUsername] : NSLocalizedString(@"TAP_TO_LINK", nil);
            cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        } else {
            cell.textLabel.text = NSLocalizedString(@"LIKED_TRACKS", nil);
            cell.detailTextLabel.text = [NSString stringWithFormat:NSLocalizedString(@"TRACKS_COUNT", nil), (unsigned long)store.likedTracks.count];
            cell.accessoryType = UITableViewCellAccessoryNone;
        }
    } else if (indexPath.section == 1) {
        if (indexPath.row == 0) {
            cell.textLabel.text = NSLocalizedString(@"QUALITY_STD", nil);
            cell.detailTextLabel.text = NSLocalizedString(@"QUALITY_STD_SUB", nil);
            cell.accessoryType = UITableViewCellAccessoryCheckmark;
        } else {
            cell.textLabel.text = NSLocalizedString(@"QUALITY_HIGH", nil);
            cell.detailTextLabel.text = NSLocalizedString(@"QUALITY_HIGH_SUB", nil);
            cell.accessoryType = UITableViewCellAccessoryNone;
        }
    } else {
        if (indexPath.row == 0) {
            cell.textLabel.text = NSLocalizedString(@"BG_AUDIO", nil);
            cell.detailTextLabel.text = NSLocalizedString(@"BG_AUDIO_SUB", nil);
            cell.accessoryType = UITableViewCellAccessoryNone;
        } else {
            cell.textLabel.text = NSLocalizedString(@"VERSION", nil);
            cell.detailTextLabel.text = @"1.2.0 (iOS 5–10 Aqua)";
            cell.accessoryType = UITableViewCellAccessoryNone;
        }
    }
    
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.section == 0 && indexPath.row == 0) {
        UIAlertView *alert = [[UIAlertView alloc] initWithTitle:NSLocalizedString(@"LINK_SC_TITLE", nil)
                                                        message:NSLocalizedString(@"LINK_SC_MSG", nil)
                                                       delegate:self
                                              cancelButtonTitle:NSLocalizedString(@"CANCEL", nil)
                                              otherButtonTitles:NSLocalizedString(@"IMPORT", nil), nil];
        alert.alertViewStyle = UIAlertViewStylePlainTextInput;
        UITextField *tf = [alert textFieldAtIndex:0];
        tf.placeholder = @"username";
        tf.text = [CWMusicStore sharedStore].syncedUsername;
        [alert show];
    }
}

- (void)alertView:(UIAlertView *)alertView clickedButtonAtIndex:(NSInteger)buttonIndex {
    if (buttonIndex == alertView.firstOtherButtonIndex) {
        UITextField *tf = [alertView textFieldAtIndex:0];
        NSString *u = tf.text;
        if (u.length > 0) {
            [_spinner startAnimating];
            [[CWMusicStore sharedStore] syncUserLikesForUsername:u completion:^(BOOL success, NSString *message, NSArray *tracks) {
                [_spinner stopAnimating];
                [_tableView reloadData];
                UIAlertView *res = [[UIAlertView alloc] initWithTitle:success ? NSLocalizedString(@"IMPORT_OK", nil) : NSLocalizedString(@"IMPORT_ERR", nil)
                                                              message:message
                                                             delegate:nil
                                                    cancelButtonTitle:@"OK"
                                                    otherButtonTitles:nil];
                [res show];
            }];
        }
    }
}

@end
