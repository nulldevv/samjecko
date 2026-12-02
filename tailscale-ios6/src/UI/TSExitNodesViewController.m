#pragma clang diagnostic ignored "-Wunguarded-availability"
#import "TSExitNodesViewController.h"
#import "TSTheme.h"
#import "TSCommon.h"
#import "TSClient.h"
#import "TSNode.h"
#import "TSAccount.h"

@interface TSExitNodesViewController ()
@property (nonatomic, strong) NSArray *exitNodes;
@property (nonatomic, strong) NSArray *subnetRouters;
@end

@implementation TSExitNodesViewController

- (instancetype)init
{
    self = [super initWithStyle:UITableViewStyleGrouped];
    if (self) {
        self.title = L(@"Exit Nodes");
    }
    return self;
}

- (void)viewDidLoad
{
    [super viewDidLoad];
    [self applyTheme];
    [self reloadRoutingData];

    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(applyTheme) name:TSThemeDidChangeNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(reloadRoutingData) name:TSNodesDidUpdateNotification object:nil];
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

- (void)reloadRoutingData
{
    NSArray *nodes = [TSClient sharedClient].cachedNodes;
    NSMutableArray *exits = [NSMutableArray array];
    NSMutableArray *subnets = [NSMutableArray array];

    for (TSNode *n in nodes) {
        if (n.isExitNode || n.isExitNodeOption) {
            [exits addObject:n];
        }
        if (n.isSubnetRouter) {
            [subnets addObject:n];
        }
    }
    self.exitNodes = exits;
    self.subnetRouters = subnets;
    [self.tableView reloadData];
}

#pragma mark - Table View Data Source

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView
{
    return 3;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section
{
    if (section == 0) return self.exitNodes.count + 1; // "None" + Exit nodes
    if (section == 1) return self.subnetRouters.count ? self.subnetRouters.count : 1;
    if (section == 2) return 2; // Wi-Fi proxy helper info & copy button
    return 0;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section
{
    if (section == 0) return L(@"Choose Tailscale Exit Node");
    if (section == 1) return L(@"Discovered Subnet Routers");
    if (section == 2) return L(@"iOS 6 Traffic Routing Assistant");
    return nil;
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section
{
    if (section == 0) {
        return L(@"When an exit node is selected, all your Internet traffic can be routed through that machine.");
    }
    if (section == 2) {
        return L(@"To route iOS 6 apps and Safari through your Tailscale exit node, go to iOS Settings -> Wi-Fi -> tap (i) on your network -> HTTP Proxy -> Manual.");
    }
    return nil;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath
{
    static NSString *CellId = @"TSExitCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:CellId];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:CellId];
    }
    TSTheme *theme = [TSTheme shared];
    cell.backgroundColor = [theme cellBackgroundColor];
    cell.textLabel.textColor = [theme primaryTextColor];
    cell.detailTextLabel.textColor = [theme secondaryTextColor];
    cell.accessoryType = UITableViewCellAccessoryNone;

    TSAccount *acc = [TSAccount sharedAccount];

    if (indexPath.section == 0) {
        if (indexPath.row == 0) {
            cell.textLabel.text = L(@"None (Direct Internet)");
            cell.detailTextLabel.text = L(@"Disable exit node routing");
            if (!acc.selectedExitNodeId.length) {
                cell.accessoryType = UITableViewCellAccessoryCheckmark;
            }
        } else {
            TSNode *node = self.exitNodes[indexPath.row - 1];
            cell.textLabel.text = node.hostname.length ? node.hostname : node.name;
            cell.detailTextLabel.text = [NSString stringWithFormat:@"%@ • %@", node.primaryIPv4, [node osDisplayName]];
            if ([acc.selectedExitNodeId isEqualToString:node.nodeId]) {
                cell.accessoryType = UITableViewCellAccessoryCheckmark;
            }
        }
    } else if (indexPath.section == 1) {
        if (self.subnetRouters.count == 0) {
            cell.textLabel.text = L(@"No subnet routers advertising routes");
            cell.detailTextLabel.text = nil;
        } else {
            TSNode *node = self.subnetRouters[indexPath.row];
            cell.textLabel.text = node.hostname;
            cell.detailTextLabel.text = [node.advertisedRoutes componentsJoinedByString:@", "];
        }
    } else if (indexPath.section == 2) {
        if (indexPath.row == 0) {
            cell.textLabel.text = L(@"Proxy Status");
            cell.detailTextLabel.text = acc.selectedExitNodeId ? L(@"Exit Node Selected") : L(@"Not configured");
        } else if (indexPath.row == 1) {
            cell.textLabel.text = L(@"Copy Wi-Fi Proxy Config");
            cell.textLabel.textColor = [theme accentColor];
            cell.detailTextLabel.text = L(@"Tap to copy Server & Port");
        }
    }

    return cell;
}

#pragma mark - Table View Delegate

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath
{
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    TSAccount *acc = [TSAccount sharedAccount];

    if (indexPath.section == 0) {
        if (indexPath.row == 0) {
            acc.selectedExitNodeId = nil;
        } else {
            TSNode *node = self.exitNodes[indexPath.row - 1];
            acc.selectedExitNodeId = node.nodeId;
        }
        [acc save];
        [self.tableView reloadData];
    } else if (indexPath.section == 2 && indexPath.row == 1) {
        NSString *proxyIp = @"100.x.y.z";
        if (acc.selectedExitNodeId) {
            for (TSNode *n in self.exitNodes) {
                if ([n.nodeId isEqualToString:acc.selectedExitNodeId] && n.primaryIPv4) {
                    proxyIp = n.primaryIPv4;
                    break;
                }
            }
        }
        NSString *info = [NSString stringWithFormat:@"Server: %@\nPort: 1080 (or 1055)", proxyIp];
        [UIPasteboard generalPasteboard].string = info;

        UIAlertView *alert = [[UIAlertView alloc] initWithTitle:L(@"Proxy Config Copied")
                                                       message:[NSString stringWithFormat:L(@"Configure in iOS Settings -> Wi-Fi -> (i) -> HTTP Proxy:\nServer: %@\nPort: 1080"), proxyIp]
                                                      delegate:nil
                                             cancelButtonTitle:L(@"OK")
                                             otherButtonTitles:nil];
        [alert show];
    }
}

@end
