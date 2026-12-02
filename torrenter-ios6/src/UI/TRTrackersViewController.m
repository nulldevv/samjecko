#import "TRTrackersViewController.h"
#import "TRTheme.h"
#import "TRCommon.h"
#import "TRTrackerClient.h"

@interface TRTrackersViewController () <UIAlertViewDelegate>
@end

@implementation TRTrackersViewController

- (void)viewDidLoad
{
    [super viewDidLoad];
    self.title = L(@"Trackers");
    self.tableView.rowHeight = 56.0;

    UIBarButtonItem *addBtn = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemAdd target:self action:@selector(promptAddTracker)];
    self.navigationItem.rightBarButtonItem = addBtn;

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

- (void)promptAddTracker
{
    UIAlertView *alert = [[UIAlertView alloc] initWithTitle:L(@"Add Tracker") message:L(@"Enter tracker announce URL:") delegate:self cancelButtonTitle:L(@"Cancel") otherButtonTitles:L(@"Add"), nil];
    alert.alertViewStyle = UIAlertViewStylePlainTextInput;
    UITextField *tf = [alert textFieldAtIndex:0];
    tf.placeholder = @"udp://... or http://...";
    [alert show];
}

- (void)alertView:(UIAlertView *)alertView clickedButtonAtIndex:(NSInteger)buttonIndex
{
    if (buttonIndex == 1) {
        UITextField *tf = [alertView textFieldAtIndex:0];
        NSString *text = [tf.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        if (text.length) {
            TRTrackerItem *item = [[TRTrackerItem alloc] initWithURL:text tier:(NSInteger)_torrent.trackers.count];
            [_torrent.trackers addObject:item];
            [self.tableView reloadData];

            [[TRTrackerClient sharedClient] announceTorrent:_torrent tracker:item event:@"started" completion:^(NSArray *peers, NSError *error) {
                [self.tableView reloadData];
            }];
        }
    }
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView
{
    return 1;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section
{
    return _torrent.trackers.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath
{
    static NSString *cellId = @"TRTrackerCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:cellId];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:cellId];
    }

    TRTrackerItem *tr = _torrent.trackers[indexPath.row];
    cell.textLabel.text = tr.url ?: @"";
    cell.textLabel.font = [UIFont boldSystemFontOfSize:14];
    cell.textLabel.textColor = [[TRTheme shared] primaryTextColor];
    cell.backgroundColor = [[TRTheme shared] cellBackgroundColor];

    cell.detailTextLabel.text = tr.statusMessage ?: @"Not announced";
    cell.detailTextLabel.textColor = (tr.status == TRTrackerStatusError) ? [[TRTheme shared] errorRedColor] : [[TRTheme shared] secondaryTextColor];

    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath
{
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    TRTrackerItem *tr = _torrent.trackers[indexPath.row];
    [[TRTrackerClient sharedClient] announceTorrent:_torrent tracker:tr event:@"started" completion:^(NSArray *peers, NSError *error) {
        [self.tableView reloadData];
    }];
}

@end
