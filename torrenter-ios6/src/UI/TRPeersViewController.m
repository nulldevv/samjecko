#import "TRPeersViewController.h"
#import "TRTheme.h"
#import "TRCommon.h"

@implementation TRPeersViewController

- (void)viewDidLoad
{
    [super viewDidLoad];
    self.title = L(@"Peers");
    self.tableView.rowHeight = 54.0;
    [self applyTheme];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(applyTheme) name:TRThemeDidChangeNotification object:nil];
}

- (void)dealloc
{
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)applyTheme
{
    TRTheme *th = [TRTheme shared];
    self.view.backgroundColor = [th tableBackgroundColor];
    self.tableView.backgroundColor = [th tableBackgroundColor];
    self.tableView.separatorColor = [th separatorColor];
    [self.tableView reloadData];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView
{
    return 1;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section
{
    return _torrent.peers.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath
{
    static NSString *cellId = @"TRPeerCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:cellId];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:cellId];
    }

    TRPeerItem *peer = _torrent.peers[indexPath.row];
    cell.textLabel.text = [NSString stringWithFormat:@"%@:%ld (%@)", peer.ip, (long)peer.port, peer.client ?: @"Peer"];
    cell.textLabel.font = [UIFont boldSystemFontOfSize:14];
    cell.textLabel.textColor = [[TRTheme shared] primaryTextColor];
    cell.backgroundColor = [[TRTheme shared] cellBackgroundColor];

    cell.detailTextLabel.text = [NSString stringWithFormat:@"Flags: %@ • DL: %@ • UL: %@", peer.flags ?: @"-", TRFormatSpeed(peer.downloadSpeed), TRFormatSpeed(peer.uploadSpeed)];
    cell.detailTextLabel.textColor = [[TRTheme shared] secondaryTextColor];

    return cell;
}

@end
