#import "RDAccountViewController.h"
#import "RDPost.h"

typedef NS_ENUM(NSInteger, RDAlertAction) {
    RDAlertActionNone = 0,
    RDAlertActionLoginPassword,
    RDAlertActionLoginToken,
    RDAlertActionCustomProxy,
    RDAlertActionLogoutConfirm
};

@interface RDAccountViewController () {
    UITableView *_tableView;
    UIActivityIndicatorView *_spinner;
    RDAlertAction _activeAction;
}
@end

@implementation RDAccountViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = NSLocalizedString(@"TAB_ACCOUNT", nil);
    self.view.backgroundColor = [UIColor colorWithRed:0.94 green:0.92 blue:0.90 alpha:1.0];
    
    _tableView = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStyleGrouped];
    _tableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _tableView.backgroundColor = [UIColor clearColor];
    _tableView.backgroundView = nil;
    _tableView.dataSource = self;
    _tableView.delegate = self;
    [self.view addSubview:_tableView];
    
    _spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleGray];
    _spinner.center = CGPointMake(self.view.bounds.size.width / 2.0, 140);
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
    if (section == 1) return NSLocalizedString(@"SEC_NETWORK", nil);
    return NSLocalizedString(@"SEC_SAVED", nil);
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    RDFeedStore *s = [RDFeedStore sharedStore];
    if (section == 0) return s.isLoggedIn ? 3 : 2;
    if (section == 1) return 2;
    return 1;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *CellId = @"RDAccCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:CellId];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:CellId];
    }
    
    RDFeedStore *s = [RDFeedStore sharedStore];
    
    if (indexPath.section == 0) {
        if (s.isLoggedIn) {
            if (indexPath.row == 0) {
                cell.textLabel.text = NSLocalizedString(@"USERNAME", nil);
                cell.detailTextLabel.text = [NSString stringWithFormat:@"u/%@", s.username];
                cell.accessoryType = UITableViewCellAccessoryNone;
            } else if (indexPath.row == 1) {
                cell.textLabel.text = NSLocalizedString(@"KARMA", nil);
                cell.detailTextLabel.text = [NSString stringWithFormat:@"%ld  •  %ld", (long)s.linkKarma, (long)s.commentKarma];
                cell.accessoryType = UITableViewCellAccessoryNone;
            } else {
                cell.textLabel.text = NSLocalizedString(@"LOG_OUT", nil);
                cell.detailTextLabel.text = @"";
                cell.textLabel.textColor = [UIColor redColor];
                cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
            }
        } else {
            if (indexPath.row == 0) {
                cell.textLabel.text = NSLocalizedString(@"SIGN_IN_REDDIT", nil);
                cell.detailTextLabel.text = NSLocalizedString(@"USER_AND_PASS", nil);
                cell.textLabel.textColor = [UIColor colorWithRed:0.86 green:0.24 blue:0.08 alpha:1.0];
                cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
            } else {
                cell.textLabel.text = NSLocalizedString(@"SIGN_IN_TOKEN", nil);
                cell.detailTextLabel.text = @"Bearer Token";
                cell.textLabel.textColor = [UIColor darkGrayColor];
                cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
            }
        }
    } else if (indexPath.section == 1) {
        if (indexPath.row == 0) {
            cell.textLabel.text = NSLocalizedString(@"CONN_MODE", nil);
            cell.detailTextLabel.text = s.isLoggedIn ? @"Official OAuth" : @"Redlib / JSON";
            cell.accessoryType = UITableViewCellAccessoryNone;
        } else {
            cell.textLabel.text = NSLocalizedString(@"INSTANCE_GATEWAY", nil);
            cell.detailTextLabel.text = s.instanceUrl;
            cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        }
    } else {
        cell.textLabel.text = NSLocalizedString(@"SAVED_POSTS", nil);
        cell.detailTextLabel.text = [NSString stringWithFormat:NSLocalizedString(@"POSTS_COUNT", nil), (unsigned long)s.savedPosts.count];
        cell.accessoryType = UITableViewCellAccessoryNone;
    }
    
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    RDFeedStore *s = [RDFeedStore sharedStore];
    
    if (indexPath.section == 0) {
        if (s.isLoggedIn) {
            if (indexPath.row == 2) {
                _activeAction = RDAlertActionLogoutConfirm;
                UIAlertView *alert = [[UIAlertView alloc] initWithTitle:@"Log Out"
                                                                message:@"Log out of Reddit account?"
                                                               delegate:self
                                                      cancelButtonTitle:@"Cancel"
                                                      otherButtonTitles:@"Log Out", nil];
                [alert show];
            }
        } else {
            if (indexPath.row == 0) {
                _activeAction = RDAlertActionLoginPassword;
                UIAlertView *alert = [[UIAlertView alloc] initWithTitle:@"Reddit Sign In"
                                                                message:@"Enter your Reddit username and password:"
                                                               delegate:self
                                                      cancelButtonTitle:@"Cancel"
                                                      otherButtonTitles:@"Log In", nil];
                alert.alertViewStyle = UIAlertViewStyleLoginAndPasswordInput;
                UITextField *u = [alert textFieldAtIndex:0];
                u.placeholder = @"Reddit Username";
                u.autocapitalizationType = UITextAutocapitalizationTypeNone;
                u.autocorrectionType = UITextAutocorrectionTypeNo;
                [alert show];
            } else {
                _activeAction = RDAlertActionLoginToken;
                UIAlertView *alert = [[UIAlertView alloc] initWithTitle:@"Reddit Bearer Token"
                                                                message:@"Paste your Reddit OAuth bearer token:"
                                                               delegate:self
                                                      cancelButtonTitle:@"Cancel"
                                                      otherButtonTitles:@"Save Token", nil];
                alert.alertViewStyle = UIAlertViewStylePlainTextInput;
                UITextField *t = [alert textFieldAtIndex:0];
                t.placeholder = @"Bearer token...";
                [alert show];
            }
        }
    } else if (indexPath.section == 1 && indexPath.row == 1) {
        _activeAction = RDAlertActionCustomProxy;
        UIAlertView *alert = [[UIAlertView alloc] initWithTitle:@"Custom Gateway"
                                                        message:@"Enter proxy or Redlib instance URL:"
                                                       delegate:self
                                              cancelButtonTitle:@"Cancel"
                                              otherButtonTitles:@"Save", nil];
        alert.alertViewStyle = UIAlertViewStylePlainTextInput;
        UITextField *t = [alert textFieldAtIndex:0];
        t.text = s.instanceUrl;
        [alert show];
    }
}

- (void)alertView:(UIAlertView *)alertView clickedButtonAtIndex:(NSInteger)buttonIndex {
    if (buttonIndex == alertView.cancelButtonIndex) {
        _activeAction = RDAlertActionNone;
        return;
    }
    
    RDFeedStore *s = [RDFeedStore sharedStore];
    
    if (_activeAction == RDAlertActionLoginPassword) {
        NSString *u = [alertView textFieldAtIndex:0].text;
        NSString *p = [alertView textFieldAtIndex:1].text;
        [_spinner startAnimating];
        [s loginWithClientId:@"" clientSecret:@"" username:u password:p completion:^(BOOL success, NSString *message) {
            [_spinner stopAnimating];
            [_tableView reloadData];
            UIAlertView *res = [[UIAlertView alloc] initWithTitle:success ? @"Logged In" : @"Error"
                                                          message:message
                                                         delegate:nil
                                                cancelButtonTitle:@"OK"
                                                otherButtonTitles:nil];
            [res show];
        }];
    } else if (_activeAction == RDAlertActionLoginToken) {
        NSString *tok = [alertView textFieldAtIndex:0].text;
        [s loginWithBearerToken:tok completion:^(BOOL success, NSString *message) {
            [_tableView reloadData];
            UIAlertView *res = [[UIAlertView alloc] initWithTitle:success ? @"Token Saved" : @"Error"
                                                          message:message
                                                         delegate:nil
                                                cancelButtonTitle:@"OK"
                                                otherButtonTitles:nil];
            [res show];
        }];
    } else if (_activeAction == RDAlertActionCustomProxy) {
        NSString *proxy = [alertView textFieldAtIndex:0].text;
        if (proxy.length > 0) {
            s.instanceUrl = proxy;
            [s savePreferences];
            [_tableView reloadData];
        }
    } else if (_activeAction == RDAlertActionLogoutConfirm) {
        [s logout];
        [_tableView reloadData];
    }
    
    _activeAction = RDAlertActionNone;
}

@end
