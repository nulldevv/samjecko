#import "TRTorrentDetailViewController.h"
#import "TRTheme.h"
#import "TRCommon.h"
#import "TRTorrentManager.h"
#import "TRDiskManager.h"
#import "TRPiecesView.h"
#import "TRFilesViewController.h"
#import "TRTrackersViewController.h"
#import "TRPeersViewController.h"

@interface TRTorrentDetailViewController () <UITableViewDataSource, UITableViewDelegate, UIActionSheetDelegate> {
    UISegmentedControl *_tabSegment;
    UIView *_containerView;
    UITableView *_infoTableView;
    TRPiecesView *_piecesView;
    TRFilesViewController *_filesVC;
    TRTrackersViewController *_trackersVC;
    TRPeersViewController *_peersVC;
    UIToolbar *_toolbar;
    UIBarButtonItem *_playPauseBtn;
    UIBarButtonItem *_sequentialBtn;
}
@end

@implementation TRTorrentDetailViewController

- (void)viewDidLoad
{
    [super viewDidLoad];
    self.title = _torrent.name ?: L(@"Details");

    _tabSegment = [[UISegmentedControl alloc] initWithItems:@[L(@"Info"), L(@"Files"), L(@"Trackers"), L(@"Peers"), L(@"Pieces")]];
    _tabSegment.segmentedControlStyle = UISegmentedControlStyleBar;
    _tabSegment.selectedSegmentIndex = 0;
    [_tabSegment addTarget:self action:@selector(segmentChanged:) forControlEvents:UIControlEventValueChanged];
    self.navigationItem.titleView = _tabSegment;

    UIBarButtonItem *actionBtn = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemAction target:self action:@selector(showActionSheet)];
    self.navigationItem.rightBarButtonItem = actionBtn;

    _containerView = [[UIView alloc] initWithFrame:self.view.bounds];
    _containerView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [self.view addSubview:_containerView];

    // Info Table View
    _infoTableView = [[UITableView alloc] initWithFrame:_containerView.bounds style:UITableViewStyleGrouped];
    _infoTableView.dataSource = self;
    _infoTableView.delegate = self;
    _infoTableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [_containerView addSubview:_infoTableView];

    // Pieces View
    _piecesView = [[TRPiecesView alloc] initWithFrame:_containerView.bounds];
    _piecesView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _piecesView.torrent = _torrent;
    _piecesView.hidden = YES;
    [_containerView addSubview:_piecesView];

    // Child VCs
    _filesVC = [[TRFilesViewController alloc] init];
    _filesVC.torrent = _torrent;
    _filesVC.view.frame = _containerView.bounds;
    _filesVC.view.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _filesVC.view.hidden = YES;
    [_containerView addSubview:_filesVC.view];
    [self addChildViewController:_filesVC];

    _trackersVC = [[TRTrackersViewController alloc] init];
    _trackersVC.torrent = _torrent;
    _trackersVC.view.frame = _containerView.bounds;
    _trackersVC.view.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _trackersVC.view.hidden = YES;
    [_containerView addSubview:_trackersVC.view];
    [self addChildViewController:_trackersVC];

    _peersVC = [[TRPeersViewController alloc] init];
    _peersVC.torrent = _torrent;
    _peersVC.view.frame = _containerView.bounds;
    _peersVC.view.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _peersVC.view.hidden = YES;
    [_containerView addSubview:_peersVC.view];
    [self addChildViewController:_peersVC];

    // Bottom Toolbar
    [self setupToolbar];

    [self applyTheme];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(applyTheme) name:TRThemeDidChangeNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(torrentDidUpdate) name:TRTorrentStatusDidChangeNotification object:nil];
}

- (void)dealloc
{
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)setupToolbar
{
    _toolbar = [[UIToolbar alloc] initWithFrame:CGRectMake(0, self.view.bounds.size.height - 44, self.view.bounds.size.width, 44)];
    _toolbar.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleTopMargin;

    [self updateToolbarButtons];
    [self.view addSubview:_toolbar];
}

- (void)updateToolbarButtons
{
    BOOL isDownloading = (_torrent.state == TRTorrentStateDownloading);
    UIBarButtonSystemItem playPauseIcon = isDownloading ? UIBarButtonSystemItemPause : UIBarButtonSystemItemPlay;
    _playPauseBtn = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:playPauseIcon target:self action:@selector(togglePlayPause)];

    NSString *seqTitle = _torrent.isSequential ? L(@"Seq: ON") : L(@"Seq: OFF");
    _sequentialBtn = [[UIBarButtonItem alloc] initWithTitle:seqTitle style:UIBarButtonItemStyleBordered target:self action:@selector(toggleSequential)];

    UIBarButtonItem *recheckBtn = [[UIBarButtonItem alloc] initWithTitle:L(@"Recheck") style:UIBarButtonItemStyleBordered target:self action:@selector(recheckTorrent)];
    UIBarButtonItem *flex1 = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemFlexibleSpace target:nil action:nil];
    UIBarButtonItem *flex2 = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemFlexibleSpace target:nil action:nil];
    UIBarButtonItem *flex3 = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemFlexibleSpace target:nil action:nil];

    _toolbar.items = @[_playPauseBtn, flex1, _sequentialBtn, flex2, recheckBtn];
}

- (void)viewWillLayoutSubviews
{
    [super viewWillLayoutSubviews];
    _toolbar.frame = CGRectMake(0, self.view.bounds.size.height - 44, self.view.bounds.size.width, 44);
    _containerView.frame = CGRectMake(0, 0, self.view.bounds.size.width, self.view.bounds.size.height - 44);
}

- (void)applyTheme
{
    TRTheme *th = [TRTheme shared];
    self.view.backgroundColor = [th tableBackgroundColor];
    _infoTableView.backgroundColor = [th tableBackgroundColor];
    _infoTableView.separatorColor = [th separatorColor];
    _toolbar.barStyle = th.isDark ? UIBarStyleBlack : UIBarStyleDefault;
    [_infoTableView reloadData];
}

- (void)torrentDidUpdate
{
    [self updateToolbarButtons];
    [_infoTableView reloadData];
    [_piecesView setNeedsDisplay];
}

- (void)segmentChanged:(UISegmentedControl *)seg
{
    _infoTableView.hidden = (seg.selectedSegmentIndex != 0);
    _filesVC.view.hidden = (seg.selectedSegmentIndex != 1);
    _trackersVC.view.hidden = (seg.selectedSegmentIndex != 2);
    _peersVC.view.hidden = (seg.selectedSegmentIndex != 3);
    _piecesView.hidden = (seg.selectedSegmentIndex != 4);

    if (seg.selectedSegmentIndex == 1) [_filesVC.tableView reloadData];
    else if (seg.selectedSegmentIndex == 2) [_trackersVC.tableView reloadData];
    else if (seg.selectedSegmentIndex == 3) [_peersVC.tableView reloadData];
    else if (seg.selectedSegmentIndex == 4) [_piecesView setNeedsDisplay];
}

- (void)togglePlayPause
{
    if (_torrent.state == TRTorrentStateDownloading) {
        [[TRTorrentManager sharedManager] pauseTorrent:_torrent];
    } else {
        [[TRTorrentManager sharedManager] startTorrent:_torrent];
    }
    [self updateToolbarButtons];
    [_infoTableView reloadData];
}

- (void)toggleSequential
{
    _torrent.isSequential = !_torrent.isSequential;
    [self updateToolbarButtons];
}

- (void)recheckTorrent
{
    [[TRDiskManager sharedManager] verifyAllPiecesForTorrent:_torrent progress:nil completion:^(BOOL complete, NSError *error) {
        [self torrentDidUpdate];
    }];
}

- (void)showActionSheet
{
    UIActionSheet *sheet = [[UIActionSheet alloc] initWithTitle:_torrent.name delegate:self cancelButtonTitle:L(@"Cancel") destructiveButtonTitle:L(@"Delete Torrent") otherButtonTitles:L(@"Delete with Files"), L(@"Copy Magnet Link"), nil];
    [sheet showInView:self.view];
}

- (void)actionSheet:(UIActionSheet *)actionSheet clickedButtonAtIndex:(NSInteger)buttonIndex
{
    if (buttonIndex == 0) {
        // Delete Torrent only
        [[TRTorrentManager sharedManager] removeTorrent:_torrent deleteFiles:NO];
        [self.navigationController popViewControllerAnimated:YES];
    } else if (buttonIndex == 1) {
        // Delete Torrent with Files
        [[TRTorrentManager sharedManager] removeTorrent:_torrent deleteFiles:YES];
        [self.navigationController popViewControllerAnimated:YES];
    } else if (buttonIndex == 2) {
        // Copy Magnet
        if (_torrent.magnetURI.length) {
            [UIPasteboard generalPasteboard].string = _torrent.magnetURI;
        } else if (_torrent.infoHashHex.length) {
            NSString *m = [NSString stringWithFormat:@"magnet:?xt=urn:btih:%@&dn=%@", _torrent.infoHashHex, [_torrent.name stringByAddingPercentEscapesUsingEncoding:NSUTF8StringEncoding]];
            [UIPasteboard generalPasteboard].string = m;
        }
    }
}

#pragma mark - Table View Data Source

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView
{
    return 3;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section
{
    if (section == 0) return 4; // Transfer
    if (section == 1) return 4; // Metadata
    if (section == 2) return 3; // Pieces & Storage
    return 0;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section
{
    if (section == 0) return L(@"Transfer Status");
    if (section == 1) return L(@"General Info");
    if (section == 2) return L(@"Pieces & Storage");
    return nil;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath
{
    static NSString *cellId = @"TRDetailCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:cellId];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:cellId];
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
    }

    cell.backgroundColor = [[TRTheme shared] cellBackgroundColor];
    cell.textLabel.textColor = [[TRTheme shared] primaryTextColor];
    cell.detailTextLabel.textColor = [[TRTheme shared] secondaryTextColor];

    if (indexPath.section == 0) {
        if (indexPath.row == 0) {
            cell.textLabel.text = L(@"Status");
            cell.detailTextLabel.text = _torrent.statusString;
        } else if (indexPath.row == 1) {
            cell.textLabel.text = L(@"Download Speed");
            cell.detailTextLabel.text = TRFormatSpeed(_torrent.downloadSpeed);
        } else if (indexPath.row == 2) {
            cell.textLabel.text = L(@"Upload Speed");
            cell.detailTextLabel.text = TRFormatSpeed(_torrent.uploadSpeed);
        } else if (indexPath.row == 3) {
            cell.textLabel.text = L(@"ETA");
            cell.detailTextLabel.text = TRFormatETA(_torrent.eta);
        }
    } else if (indexPath.section == 1) {
        if (indexPath.row == 0) {
            cell.textLabel.text = L(@"Total Size");
            cell.detailTextLabel.text = TRFormatBytes(_torrent.totalSize);
        } else if (indexPath.row == 1) {
            cell.textLabel.text = L(@"Downloaded");
            cell.detailTextLabel.text = TRFormatBytes(_torrent.downloadedBytes);
        } else if (indexPath.row == 2) {
            cell.textLabel.text = L(@"Share Ratio");
            cell.detailTextLabel.text = TRFormatRatio(_torrent.ratio);
        } else if (indexPath.row == 3) {
            cell.textLabel.text = L(@"Info Hash");
            cell.detailTextLabel.text = [_torrent.infoHashHex substringToIndex:MIN((NSUInteger)16, _torrent.infoHashHex.length)];
        }
    } else if (indexPath.section == 2) {
        if (indexPath.row == 0) {
            cell.textLabel.text = L(@"Pieces");
            cell.detailTextLabel.text = [NSString stringWithFormat:@"%lu / %lu (%@)", (unsigned long)_torrent.completedPieces.count, (unsigned long)_torrent.pieceCount, TRFormatBytes(_torrent.pieceLength)];
        } else if (indexPath.row == 1) {
            cell.textLabel.text = L(@"Sequential");
            cell.detailTextLabel.text = _torrent.isSequential ? L(@"Yes (Stream Ready)") : L(@"No (Swarm Health)");
        } else if (indexPath.row == 2) {
            cell.textLabel.text = L(@"Save Path");
            cell.detailTextLabel.text = [_torrent.savePath lastPathComponent];
        }
    }

    return cell;
}

@end
