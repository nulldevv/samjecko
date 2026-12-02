#import "TRFilesViewController.h"
#import "TRTheme.h"
#import "TRCommon.h"

@implementation TRFilesViewController

- (void)viewDidLoad
{
    [super viewDidLoad];
    self.title = L(@"Files");
    self.tableView.rowHeight = 52.0;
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
    return _torrent.files.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath
{
    static NSString *cellId = @"TRFileCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:cellId];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:cellId];
    }

    TRFileItem *file = _torrent.files[indexPath.row];
    cell.textLabel.text = file.name ?: L(@"File");
    cell.textLabel.textColor = file.selected ? [[TRTheme shared] primaryTextColor] : [UIColor lightGrayColor];
    cell.backgroundColor = [[TRTheme shared] cellBackgroundColor];

    int pct = (int)(file.progress * 100);
    NSString *prioStr = @"Normal";
    if (file.priority == TRFilePriorityHigh) prioStr = @"High";
    else if (file.priority == TRFilePriorityLow) prioStr = @"Low";
    else if (file.priority == TRFilePrioritySkip) prioStr = @"Skip";

    cell.detailTextLabel.text = [NSString stringWithFormat:@"%@ • %d%% • Priority: %@", TRFormatBytes(file.size), pct, prioStr];
    cell.detailTextLabel.textColor = [[TRTheme shared] secondaryTextColor];

    cell.accessoryType = file.selected ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;

    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath
{
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    TRFileItem *file = _torrent.files[indexPath.row];
    file.selected = !file.selected;
    file.priority = file.selected ? TRFilePriorityNormal : TRFilePrioritySkip;
    [self.tableView reloadRowsAtIndexPaths:@[indexPath] withRowAnimation:UITableViewRowAnimationNone];
}

@end
