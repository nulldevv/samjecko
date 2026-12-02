#pragma clang diagnostic ignored "-Wunguarded-availability"
#import "TSNodeDetailViewController.h"
#import "TSTheme.h"
#import "TSCommon.h"
#import "TSClient.h"
#import "TSDiagnostics.h"
#import "TSDiagnosticsViewController.h"

@interface TSNodeDetailViewController () <UIActionSheetDelegate, UIAlertViewDelegate>
@property (nonatomic, strong) TSNode *node;
@end

@implementation TSNodeDetailViewController

- (instancetype)initWithNode:(TSNode *)node
{
    self = [super initWithStyle:UITableViewStyleGrouped];
    if (self) {
        _node = node;
        self.title = node.hostname.length ? node.hostname : node.name;
    }
    return self;
}

- (void)viewDidLoad
{
    [super viewDidLoad];
    [self applyTheme];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(applyTheme) name:TSThemeDidChangeNotification object:nil];
}

- (void)applyTheme
{
    TSTheme *theme = [TSTheme shared];
    self.tableView.backgroundColor = [theme tableBackgroundColor];
    self.tableView.separatorColor = [theme separatorColor];
    TSModernSetTableViewDark(self.tableView, theme.isDark);
    [self.tableView reloadData];
}

#pragma mark - Table View Data Source

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView
{
    return 5;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section
{
    switch (section) {
        case 0: return 5; // Status, Hostname, OS, Owner, Key Expiry
        case 1: return 3; // IPv4, IPv6, MagicDNS
        case 2: return 3; // Exit node, Subnet routes, DERP Relay
        case 3: return 4; // Ping, Port Scan, Copy SSH, Open HTTP
        case 4: return 2; // Authorize, Remove
        default: return 0;
    }
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section
{
    switch (section) {
        case 0: return L(@"Machine Information");
        case 1: return L(@"Tailscale Addresses");
        case 2: return L(@"Routing & Connectivity");
        case 3: return L(@"Tools & Actions");
        case 4: return L(@"Tailnet Administration");
        default: return nil;
    }
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath
{
    static NSString *DetailCell = @"TSDetailCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:DetailCell];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:DetailCell];
    }

    TSTheme *theme = [TSTheme shared];
    cell.backgroundColor = [theme cellBackgroundColor];
    cell.textLabel.textColor = [theme primaryTextColor];
    cell.detailTextLabel.textColor = [theme secondaryTextColor];
    cell.accessoryType = UITableViewCellAccessoryNone;

    switch (indexPath.section) {
        case 0: { // Machine Info
            if (indexPath.row == 0) {
                cell.textLabel.text = L(@"Status");
                cell.detailTextLabel.text = [self.node statusDescription];
                cell.detailTextLabel.textColor = self.node.isOnline ? [theme onlineGreenColor] : [theme offlineGreyColor];
            } else if (indexPath.row == 1) {
                cell.textLabel.text = L(@"Hostname");
                cell.detailTextLabel.text = self.node.hostname ?: @"-";
            } else if (indexPath.row == 2) {
                cell.textLabel.text = L(@"Operating System");
                cell.detailTextLabel.text = [self.node osDisplayName];
            } else if (indexPath.row == 3) {
                cell.textLabel.text = L(@"Owner");
                cell.detailTextLabel.text = self.node.user ?: @"-";
            } else if (indexPath.row == 4) {
                cell.textLabel.text = L(@"Key Expiry");
                cell.detailTextLabel.text = self.node.keyExpiryDisabled ? L(@"Never") :
                    (self.node.expires ? TSFormatRelativeDate(self.node.expires) : L(@"Active"));
            }
            break;
        }
        case 1: { // Addresses
            if (indexPath.row == 0) {
                cell.textLabel.text = L(@"IPv4");
                cell.detailTextLabel.text = self.node.primaryIPv4 ?: L(@"None");
                cell.accessoryType = UITableViewCellAccessoryDetailDisclosureButton;
            } else if (indexPath.row == 1) {
                cell.textLabel.text = L(@"IPv6");
                cell.detailTextLabel.text = self.node.primaryIPv6 ?: L(@"None");
                cell.accessoryType = UITableViewCellAccessoryDetailDisclosureButton;
            } else if (indexPath.row == 2) {
                cell.textLabel.text = L(@"MagicDNS");
                cell.detailTextLabel.text = self.node.fqdn;
                cell.accessoryType = UITableViewCellAccessoryDetailDisclosureButton;
            }
            break;
        }
        case 2: { // Routing & Connectivity
            if (indexPath.row == 0) {
                cell.textLabel.text = L(@"Exit Node");
                cell.detailTextLabel.text = self.node.isExitNode ? L(@"Active Exit Node") :
                    (self.node.isExitNodeOption ? L(@"Allowed / Offered") : L(@"No"));
            } else if (indexPath.row == 1) {
                cell.textLabel.text = L(@"Subnet Routes");
                cell.detailTextLabel.text = self.node.advertisedRoutes.count ?
                    [self.node.advertisedRoutes componentsJoinedByString:@", "] : L(@"None");
            } else if (indexPath.row == 2) {
                cell.textLabel.text = L(@"DERP Relay");
                cell.detailTextLabel.text = self.node.derpRegion.length ?
                    [NSString stringWithFormat:@"%@ (%ld ms)", [self.node.derpRegion uppercaseString], (long)self.node.latencyMs] :
                    L(@"Direct / Mesh");
            }
            break;
        }
        case 3: { // Tools & Actions
            cell.detailTextLabel.text = nil;
            if (indexPath.row == 0) {
                cell.textLabel.text = L(@"Ping Machine");
                cell.textLabel.textColor = [theme accentColor];
                cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
            } else if (indexPath.row == 1) {
                cell.textLabel.text = L(@"Scan Services / Ports");
                cell.textLabel.textColor = [theme accentColor];
                cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
            } else if (indexPath.row == 2) {
                cell.textLabel.text = L(@"Copy Tailscale SSH Command");
                cell.textLabel.textColor = [theme sshPurpleColor];
            } else if (indexPath.row == 3) {
                cell.textLabel.text = L(@"Open Web Service in Safari");
                cell.textLabel.textColor = [theme accentColor];
            }
            break;
        }
        case 4: { // Administration
            if (indexPath.row == 0) {
                cell.textLabel.text = L(@"Authorized Device");
                cell.detailTextLabel.text = self.node.isAuthorized ? L(@"Yes") : L(@"Pending Approval");
                cell.textLabel.textColor = [theme primaryTextColor];
            } else if (indexPath.row == 1) {
                cell.textLabel.text = L(@"Remove from Tailnet");
                cell.textLabel.textColor = [UIColor redColor];
                cell.detailTextLabel.text = nil;
            }
            break;
        }
    }
    return cell;
}

#pragma mark - Table View Delegate

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath
{
    [tableView deselectRowAtIndexPath:indexPath animated:YES];

    if (indexPath.section == 1) {
        // Copy address
        NSString *val = (indexPath.row == 0) ? self.node.primaryIPv4 :
                        (indexPath.row == 1) ? self.node.primaryIPv6 : self.node.fqdn;
        if (val.length) {
            [UIPasteboard generalPasteboard].string = val;
            UIAlertView *alert = [[UIAlertView alloc] initWithTitle:L(@"Copied to Clipboard")
                                                           message:val
                                                          delegate:nil
                                                 cancelButtonTitle:L(@"OK")
                                                 otherButtonTitles:nil];
            [alert show];
        }
    } else if (indexPath.section == 3) {
        if (indexPath.row == 0) {
            // Ping
            TSDiagnosticsViewController *diag = [[TSDiagnosticsViewController alloc] initWithInitialHost:self.node.primaryIPv4 mode:0];
            [self.navigationController pushViewController:diag animated:YES];
        } else if (indexPath.row == 1) {
            // Port scan
            TSDiagnosticsViewController *diag = [[TSDiagnosticsViewController alloc] initWithInitialHost:self.node.primaryIPv4 mode:1];
            [self.navigationController pushViewController:diag animated:YES];
        } else if (indexPath.row == 2) {
            // Copy SSH
            NSString *user = self.node.user.length ? self.node.user : @"root";
            NSString *target = self.node.hostname.length ? self.node.hostname : self.node.primaryIPv4;
            NSString *cmd = [NSString stringWithFormat:@"ssh %@@%@", user, target];
            [UIPasteboard generalPasteboard].string = cmd;
            UIAlertView *alert = [[UIAlertView alloc] initWithTitle:L(@"SSH Command Copied")
                                                           message:cmd
                                                          delegate:nil
                                                 cancelButtonTitle:L(@"OK")
                                                 otherButtonTitles:nil];
            [alert show];
        } else if (indexPath.row == 3) {
            // Open in Safari
            if (self.node.primaryIPv4.length) {
                NSString *urlStr = [NSString stringWithFormat:@"http://%@/", self.node.primaryIPv4];
                [[UIApplication sharedApplication] openURL:[NSURL URLWithString:urlStr]];
            }
        }
    } else if (indexPath.section == 4) {
        if (indexPath.row == 0) {
            // Toggle authorization
            BOOL newAuth = !self.node.isAuthorized;
            [[TSClient sharedClient] setDeviceAuthorized:self.node.nodeId authorized:newAuth completion:^(BOOL success, NSError *error) {
                if (success) {
                    self.node.isAuthorized = newAuth;
                    [self.tableView reloadData];
                }
            }];
        } else if (indexPath.row == 1) {
            // Remove node confirmation
            UIAlertView *alert = [[UIAlertView alloc] initWithTitle:L(@"Remove Device")
                                                           message:[NSString stringWithFormat:L(@"Are you sure you want to remove %@ from your tailnet?"), self.node.hostname]
                                                          delegate:self
                                                 cancelButtonTitle:L(@"Cancel")
                                                 otherButtonTitles:L(@"Remove"), nil];
            alert.tag = 100;
            [alert show];
        }
    }
}

- (void)alertView:(UIAlertView *)alertView clickedButtonAtIndex:(NSInteger)buttonIndex
{
    if (alertView.tag == 100 && buttonIndex == 1) {
        [[TSClient sharedClient] deleteDevice:self.node.nodeId completion:^(BOOL success, NSError *error) {
            if (success) {
                [self.navigationController popViewControllerAnimated:YES];
            }
        }];
    }
}

@end
