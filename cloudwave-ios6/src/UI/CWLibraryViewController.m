#import "CWLibraryViewController.h"
#import "CWTrack.h"
#import "CWPlayerManager.h"
#import "CWNowPlayingViewController.h"

@interface CWLibraryViewController () {
    UITableView *_tableView;
    UISegmentedControl *_seg;
}
@end

@implementation CWLibraryViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = NSLocalizedString(@"TAB_LIBRARY", nil);
    self.view.backgroundColor = [UIColor colorWithRed:0.95 green:0.94 blue:0.93 alpha:1.0];
    
    _seg = [[UISegmentedControl alloc] initWithItems:@[NSLocalizedString(@"LIKED_TRACKS", nil), NSLocalizedString(@"HISTORY", nil)]];
    _seg.segmentedControlStyle = UISegmentedControlStyleBar;
    _seg.selectedSegmentIndex = 0;
    _seg.tintColor = [UIColor colorWithRed:0.95 green:0.33 blue:0.02 alpha:1.0];
    [_seg addTarget:self action:@selector(segChanged:) forControlEvents:UIControlEventValueChanged];
    self.navigationItem.titleView = _seg;
    
    _tableView = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStylePlain];
    _tableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _tableView.dataSource = self;
    _tableView.delegate = self;
    _tableView.rowHeight = 60.0;
    [self.view addSubview:_tableView];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [_tableView reloadData];
}

- (void)segChanged:(UISegmentedControl *)seg {
    [_tableView reloadData];
}

- (NSArray *)currentList {
    if (_seg.selectedSegmentIndex == 0) {
        return [CWMusicStore sharedStore].likedTracks;
    }
    return [CWMusicStore sharedStore].historyTracks;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    NSArray *list = [self currentList];
    return list.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *CellId = @"CWLibCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:CellId];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:CellId];
        cell.textLabel.font = [UIFont boldSystemFontOfSize:14.0];
        cell.detailTextLabel.font = [UIFont systemFontOfSize:12.0];
        cell.detailTextLabel.textColor = [UIColor grayColor];
    }
    
    CWTrack *t = [self currentList][indexPath.row];
    cell.textLabel.text = t.title;
    cell.detailTextLabel.text = [NSString stringWithFormat:@"%@  •  %@", t.artist, [t formattedDuration]];
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    CWTrack *t = [self currentList][indexPath.row];
    [[CWPlayerManager sharedManager] playTrack:t];
    
    CWNowPlayingViewController *npVC = [[CWNowPlayingViewController alloc] init];
    npVC.track = t;
    [self.navigationController pushViewController:npVC animated:YES];
}

@end
