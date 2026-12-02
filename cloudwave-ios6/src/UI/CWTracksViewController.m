#import "CWTracksViewController.h"
#import "CWTrack.h"
#import "CWPlayerManager.h"
#import "CWNowPlayingViewController.h"
#import "CWIcons.h"
#import "NKNet.h"
#import <QuartzCore/QuartzCore.h>

@interface CWTracksViewController () <UISearchBarDelegate, UITableViewDataSource, UITableViewDelegate, CWPlayerDelegate> {
    UIView *_headerContainer;
    UITableView *_tableView;
    UISearchBar *_searchBar;
    UISegmentedControl *_sectionSeg;
    UIScrollView *_genreScrollView;
    UIActivityIndicatorView *_spinner;
    UILabel *_emptyStateLabel;
    
    NSArray *_displayedTracks;
    NSString *_currentSearchQuery;
    NSString *_selectedGenre;
    NSMutableDictionary *_artworkCache;
    NSTimer *_searchDebounceTimer;
    
    // Bottom Mini-Player Bar
    UIView *_miniPlayerBar;
    UILabel *_miniTitleLabel;
    UILabel *_miniArtistLabel;
    UIButton *_miniPlayButton;
}
@end

@implementation CWTracksViewController

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"CloudWave";
    self.view.backgroundColor = [UIColor colorWithRed:0.95 green:0.95 blue:0.96 alpha:1.0];
    _artworkCache = [NSMutableDictionary dictionary];
    _selectedGenre = @"All";
    
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(onPlayerStateNotification:)
                                                 name:CWPlayerStateChangedNotification
                                               object:nil];
    
    UIBarButtonItem *npBtn = [[UIBarButtonItem alloc] initWithTitle:NSLocalizedString(@"NOW_PLAYING", nil)
                                                              style:UIBarButtonItemStyleBordered
                                                             target:self
                                                             action:@selector(nowPlayingTapped)];
    self.navigationItem.rightBarButtonItem = npBtn;
    
    [self setupHeaderAndTable];
    [self setupMiniPlayerBar];
    
    // Automatically load live trending tracks from SoundCloud
    [self loadLiveTrending];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self updateMiniPlayerState];
    [_tableView reloadData];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGFloat w = self.view.bounds.size.width;
    CGFloat h = self.view.bounds.size.height;
    CGFloat barH = 52.0;
    _miniPlayerBar.frame = CGRectMake(0, h - barH, w, barH);
    _spinner.center = CGPointMake(w / 2.0, h * 0.55);
    _emptyStateLabel.frame = CGRectMake(20, 145, w - 40, 50);
}

- (void)onPlayerStateNotification:(NSNotification *)note {
    [self updateMiniPlayerState];
}

- (void)setupHeaderAndTable {
    CGFloat w = self.view.bounds.size.width;
    
    _headerContainer = [[UIView alloc] initWithFrame:CGRectMake(0, 0, w, 122)];
    _headerContainer.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    _headerContainer.backgroundColor = [UIColor colorWithRed:0.86 green:0.30 blue:0.02 alpha:1.0];
    
    // Segmented Switch: Trending vs Search
    NSArray *items = @[NSLocalizedString(@"TRENDING_CHARTS", nil), NSLocalizedString(@"SEARCH_TRACKS", nil)];
    _sectionSeg = [[UISegmentedControl alloc] initWithItems:items];
    _sectionSeg.frame = CGRectMake(12, 7, w - 24, 30);
    _sectionSeg.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    _sectionSeg.segmentedControlStyle = UISegmentedControlStyleBar;
    _sectionSeg.tintColor = [UIColor colorWithRed:0.95 green:0.33 blue:0.02 alpha:1.0];
    _sectionSeg.selectedSegmentIndex = 0;
    [_sectionSeg addTarget:self action:@selector(sectionChanged:) forControlEvents:UIControlEventValueChanged];
    [_headerContainer addSubview:_sectionSeg];
    
    // Search Bar
    _searchBar = [[UISearchBar alloc] initWithFrame:CGRectMake(0, 42, w, 44)];
    _searchBar.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    _searchBar.delegate = self;
    _searchBar.placeholder = NSLocalizedString(@"SEARCH_PLACEHOLDER", nil);
    _searchBar.tintColor = [UIColor colorWithRed:0.95 green:0.33 blue:0.02 alpha:1.0];
    [_headerContainer addSubview:_searchBar];
    
    // Genre Scroll View
    _genreScrollView = [[UIScrollView alloc] initWithFrame:CGRectMake(0, 86, w, 36)];
    _genreScrollView.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    _genreScrollView.showsHorizontalScrollIndicator = NO;
    _genreScrollView.backgroundColor = [UIColor colorWithRed:0.13 green:0.14 blue:0.16 alpha:1.0];
    
    NSArray *genres = [CWMusicStore sharedStore].genres;
    CGFloat gx = 10.0;
    for (int i = 0; i < (int)genres.count; i++) {
        NSString *g = genres[i];
        UIButton *btn = [UIButton buttonWithType:UIButtonTypeCustom];
        btn.tag = 100 + i;
        [btn setTitle:g forState:UIControlStateNormal];
        btn.titleLabel.font = [UIFont boldSystemFontOfSize:12.0];
        BOOL sel = [g isEqualToString:_selectedGenre];
        [btn setTitleColor:sel ? [UIColor whiteColor] : [UIColor colorWithWhite:0.82 alpha:1.0] forState:UIControlStateNormal];
        btn.backgroundColor = sel ? [UIColor colorWithRed:1.0 green:0.33 blue:0.0 alpha:1.0] : [UIColor colorWithWhite:0.22 alpha:1.0];
        btn.layer.cornerRadius = 12.0;
        
        CGSize sz = [g sizeWithFont:[UIFont boldSystemFontOfSize:12.0]];
        CGFloat btnW = MAX(52.0, sz.width + 18.0);
        btn.frame = CGRectMake(gx, 5, btnW, 26);
        [btn addTarget:self action:@selector(genreTapped:) forControlEvents:UIControlEventTouchUpInside];
        [_genreScrollView addSubview:btn];
        gx += btnW + 8;
    }
    _genreScrollView.contentSize = CGSizeMake(gx + 10, 36);
    [_headerContainer addSubview:_genreScrollView];
    
    // Table View
    _tableView = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStylePlain];
    _tableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _tableView.dataSource = self;
    _tableView.delegate = self;
    _tableView.rowHeight = 62.0;
    _tableView.tableHeaderView = _headerContainer;
    [self.view addSubview:_tableView];
    
    // Loading Spinner
    _spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleWhiteLarge];
    _spinner.color = [UIColor colorWithRed:1.0 green:0.33 blue:0.0 alpha:1.0];
    _spinner.center = CGPointMake(w / 2.0, 220.0);
    _spinner.hidesWhenStopped = YES;
    [self.view addSubview:_spinner];
    
    // Empty state label
    _emptyStateLabel = [[UILabel alloc] initWithFrame:CGRectMake(20, 145, w - 40, 50)];
    _emptyStateLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    _emptyStateLabel.font = [UIFont boldSystemFontOfSize:14.0];
    _emptyStateLabel.textColor = [UIColor darkGrayColor];
    _emptyStateLabel.backgroundColor = [UIColor clearColor];
    _emptyStateLabel.numberOfLines = 2;
    _emptyStateLabel.textAlignment = (NSTextAlignment)1;
    _emptyStateLabel.hidden = YES;
    [self.view addSubview:_emptyStateLabel];
}

- (void)updateHeaderHeightForSearchMode:(BOOL)isSearch {
    CGFloat w = self.view.bounds.size.width;
    _genreScrollView.hidden = isSearch;
    _headerContainer.frame = CGRectMake(0, 0, w, isSearch ? 86.0 : 122.0);
    _tableView.tableHeaderView = _headerContainer;
}

- (void)setupMiniPlayerBar {
    CGFloat w = self.view.bounds.size.width;
    CGFloat barH = 52.0;
    
    _miniPlayerBar = [[UIView alloc] initWithFrame:CGRectMake(0, self.view.bounds.size.height - barH, w, barH)];
    _miniPlayerBar.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleTopMargin;
    _miniPlayerBar.backgroundColor = [UIColor colorWithRed:0.12 green:0.13 blue:0.15 alpha:0.97];
    
    UIView *line = [[UIView alloc] initWithFrame:CGRectMake(0, 0, w, 2)];
    line.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    line.backgroundColor = [UIColor colorWithRed:1.0 green:0.33 blue:0.0 alpha:1.0];
    [_miniPlayerBar addSubview:line];
    
    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(nowPlayingTapped)];
    [_miniPlayerBar addGestureRecognizer:tap];
    
    _miniTitleLabel = [[UILabel alloc] initWithFrame:CGRectMake(14, 6, w - 70, 20)];
    _miniTitleLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    _miniTitleLabel.backgroundColor = [UIColor clearColor];
    _miniTitleLabel.font = [UIFont boldSystemFontOfSize:14.0];
    _miniTitleLabel.textColor = [UIColor whiteColor];
    [_miniPlayerBar addSubview:_miniTitleLabel];
    
    _miniArtistLabel = [[UILabel alloc] initWithFrame:CGRectMake(14, 26, w - 70, 18)];
    _miniArtistLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    _miniArtistLabel.backgroundColor = [UIColor clearColor];
    _miniArtistLabel.font = [UIFont systemFontOfSize:12.0];
    _miniArtistLabel.textColor = [UIColor colorWithRed:1.0 green:0.48 blue:0.15 alpha:1.0];
    [_miniPlayerBar addSubview:_miniArtistLabel];
    
    _miniPlayButton = [UIButton buttonWithType:UIButtonTypeCustom];
    _miniPlayButton.frame = CGRectMake(w - 48, 8, 36, 36);
    _miniPlayButton.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
    _miniPlayButton.backgroundColor = [UIColor colorWithRed:1.0 green:0.33 blue:0.0 alpha:1.0];
    _miniPlayButton.layer.cornerRadius = 18.0;
    [_miniPlayButton setImage:[CWIcons playIcon:CGSizeMake(18, 18) color:[UIColor whiteColor]] forState:UIControlStateNormal];
    [_miniPlayButton addTarget:self action:@selector(miniPlayPauseTapped:) forControlEvents:UIControlEventTouchUpInside];
    [_miniPlayerBar addSubview:_miniPlayButton];
    
    _miniPlayerBar.hidden = YES;
    [self.view addSubview:_miniPlayerBar];
}

- (void)updateMiniPlayerState {
    CWPlayerManager *pm = [CWPlayerManager sharedManager];
    if (pm.currentTrack) {
        _miniPlayerBar.hidden = NO;
        _miniTitleLabel.text = pm.currentTrack.title;
        _miniArtistLabel.text = pm.isBuffering ? [NSString stringWithFormat:@"%@ • %@", NSLocalizedString(@"BUFFERING_STREAM", nil), pm.currentTrack.artist] : pm.currentTrack.artist;
        UIImage *icon = pm.isPlaying ? [CWIcons pauseIcon:CGSizeMake(18, 18) color:[UIColor whiteColor]] : [CWIcons playIcon:CGSizeMake(18, 18) color:[UIColor whiteColor]];
        [_miniPlayButton setImage:icon forState:UIControlStateNormal];
        _tableView.contentInset = UIEdgeInsetsMake(0, 0, 52, 0);
    } else {
        _miniPlayerBar.hidden = YES;
        _tableView.contentInset = UIEdgeInsetsZero;
    }
}

- (void)miniPlayPauseTapped:(UIButton *)btn {
    [[CWPlayerManager sharedManager] togglePlayPause];
    [self updateMiniPlayerState];
}

- (void)loadLiveTrending {
    [_spinner startAnimating];
    _emptyStateLabel.hidden = YES;
    
    [[CWMusicStore sharedStore] fetchTrendingTracksForGenre:_selectedGenre completion:^(NSArray *tracks, NSError *error) {
        [_spinner stopAnimating];
        if (tracks.count > 0) {
            _displayedTracks = tracks;
            _emptyStateLabel.hidden = YES;
        } else {
            _displayedTracks = @[];
            _emptyStateLabel.text = NSLocalizedString(@"CHARTS_ERROR", nil);
            _emptyStateLabel.hidden = NO;
        }
        [_tableView reloadData];
    }];
}

- (void)genreTapped:(UIButton *)btn {
    NSArray *genres = [CWMusicStore sharedStore].genres;
    NSInteger idx = btn.tag - 100;
    if (idx >= 0 && idx < (NSInteger)genres.count) {
        _selectedGenre = genres[idx];
        
        for (UIView *v in _genreScrollView.subviews) {
            if ([v isKindOfClass:[UIButton class]]) {
                UIButton *b = (UIButton *)v;
                BOOL sel = (b.tag == btn.tag);
                [b setTitleColor:sel ? [UIColor whiteColor] : [UIColor colorWithWhite:0.82 alpha:1.0] forState:UIControlStateNormal];
                b.backgroundColor = sel ? [UIColor colorWithRed:1.0 green:0.33 blue:0.0 alpha:1.0] : [UIColor colorWithWhite:0.22 alpha:1.0];
            }
        }
        
        [self loadLiveTrending];
    }
}

- (void)sectionChanged:(UISegmentedControl *)seg {
    [_searchBar resignFirstResponder];
    [_searchBar setShowsCancelButton:NO animated:YES];
    if (seg.selectedSegmentIndex == 0) {
        [self updateHeaderHeightForSearchMode:NO];
        [self loadLiveTrending];
    } else {
        [self updateHeaderHeightForSearchMode:YES];
        if (_searchBar.text.length > 0) {
            [self performSearchWithQuery:_searchBar.text];
        } else if (_currentSearchQuery.length > 0) {
            _searchBar.text = _currentSearchQuery;
            [self performSearchWithQuery:_currentSearchQuery];
        } else {
            _displayedTracks = @[];
            _emptyStateLabel.text = NSLocalizedString(@"SEARCH_PROMPT", nil);
            _emptyStateLabel.hidden = NO;
            [_tableView reloadData];
            [_searchBar becomeFirstResponder];
        }
    }
}

- (void)performSearchWithQuery:(NSString *)query {
    NSString *trimmed = [query stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (trimmed.length == 0) return;
    _currentSearchQuery = trimmed;
    [_spinner startAnimating];
    _emptyStateLabel.hidden = YES;
    
    [[CWMusicStore sharedStore] searchSoundCloudWithQuery:trimmed completion:^(NSArray *tracks, NSError *error) {
        [_spinner stopAnimating];
        _displayedTracks = tracks ?: @[];
        _emptyStateLabel.hidden = (_displayedTracks.count > 0);
        if (_displayedTracks.count == 0) {
            _emptyStateLabel.text = [NSString stringWithFormat:NSLocalizedString(@"NO_TRACKS_FOUND", nil), trimmed];
        }
        [_tableView reloadData];
    }];
}

#pragma mark - Search Bar Delegate

- (void)searchBarTextDidBeginEditing:(UISearchBar *)searchBar {
    [searchBar setShowsCancelButton:YES animated:YES];
}

- (void)searchBarCancelButtonClicked:(UISearchBar *)searchBar {
    [_searchDebounceTimer invalidate];
    _searchDebounceTimer = nil;
    [searchBar resignFirstResponder];
    [searchBar setShowsCancelButton:NO animated:YES];
}

- (void)searchBar:(UISearchBar *)searchBar textDidChange:(NSString *)searchText {
    [_searchDebounceTimer invalidate];
    NSString *trimmed = [searchText stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (trimmed.length >= 3) {
        _searchDebounceTimer = [NSTimer scheduledTimerWithTimeInterval:0.65
                                                                target:self
                                                              selector:@selector(onDebouncedSearch)
                                                              userInfo:nil
                                                               repeats:NO];
    }
}

- (void)onDebouncedSearch {
    if (_searchBar.text.length >= 3) {
        _sectionSeg.selectedSegmentIndex = 1;
        [self updateHeaderHeightForSearchMode:YES];
        [self performSearchWithQuery:_searchBar.text];
    }
}

- (void)searchBarSearchButtonClicked:(UISearchBar *)searchBar {
    [_searchDebounceTimer invalidate];
    _searchDebounceTimer = nil;
    [searchBar resignFirstResponder];
    [searchBar setShowsCancelButton:NO animated:YES];
    if (searchBar.text.length > 0) {
        _sectionSeg.selectedSegmentIndex = 1;
        [self updateHeaderHeightForSearchMode:YES];
        [self performSearchWithQuery:searchBar.text];
    }
}

#pragma mark - Table View Data Source

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return _displayedTracks.count;
}

- (UIImage *)placeholderArtworkImage {
    static UIImage *placeholder = nil;
    if (!placeholder) {
        placeholder = [CWIcons placeholderArtwork:CGSizeMake(44, 44)];
    }
    return placeholder;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *CellId = @"CWTrackCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:CellId];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:CellId];
        cell.textLabel.font = [UIFont boldSystemFontOfSize:14.0];
        cell.textLabel.textColor = [UIColor colorWithWhite:0.12 alpha:1.0];
        cell.detailTextLabel.font = [UIFont systemFontOfSize:12.0];
        cell.detailTextLabel.textColor = [UIColor colorWithWhite:0.45 alpha:1.0];
        cell.imageView.layer.cornerRadius = 4.0;
        cell.imageView.layer.masksToBounds = YES;
        
        UIButton *likeBtn = [UIButton buttonWithType:UIButtonTypeCustom];
        likeBtn.frame = CGRectMake(0, 0, 36, 36);
        likeBtn.tag = 200;
        cell.accessoryView = likeBtn;
    }
    
    CWTrack *t = _displayedTracks[indexPath.row];
    cell.textLabel.text = t.title;
    cell.detailTextLabel.text = [NSString stringWithFormat:@"%@  •  %@  •  %@", t.artist, [t formattedDuration], [t formattedPlays]];
    
    UIImage *cached = t.artworkUrl ? _artworkCache[t.artworkUrl] : nil;
    if (cached) {
        cell.imageView.image = cached;
    } else {
        cell.imageView.image = [self placeholderArtworkImage];
        if (t.artworkUrl.length > 0) {
            NSString *artUrl = t.artworkUrl;
            NKImage(artUrl, ^(UIImage *img) {
                if (img) {
                    UIGraphicsBeginImageContextWithOptions(CGSizeMake(44, 44), YES, 0.0);
                    [img drawInRect:CGRectMake(0, 0, 44, 44)];
                    UIImage *thumb = UIGraphicsGetImageFromCurrentImageContext();
                    UIGraphicsEndImageContext();
                    if (thumb) {
                        _artworkCache[artUrl] = thumb;
                        UITableViewCell *visCell = [tableView cellForRowAtIndexPath:indexPath];
                        if (visCell) {
                            visCell.imageView.image = thumb;
                            [visCell setNeedsLayout];
                        }
                    }
                }
            });
        }
    }
    
    UIButton *likeBtn = (UIButton *)cell.accessoryView;
    BOOL isLiked = [[CWMusicStore sharedStore] isTrackLiked:t];
    UIColor *orange = [UIColor colorWithRed:1.0 green:0.33 blue:0.0 alpha:1.0];
    [likeBtn setImage:[CWIcons heartIconFilled:isLiked size:CGSizeMake(20, 20) color:orange] forState:UIControlStateNormal];
    [likeBtn removeTarget:nil action:NULL forControlEvents:UIControlEventAllEvents];
    [likeBtn addTarget:self action:@selector(likeTapped:) forControlEvents:UIControlEventTouchUpInside];
    
    return cell;
}

- (void)likeTapped:(UIButton *)btn {
    CGPoint btnPos = [btn convertPoint:CGPointZero toView:_tableView];
    NSIndexPath *ip = [_tableView indexPathForRowAtPoint:btnPos];
    if (ip && ip.row < (NSInteger)_displayedTracks.count) {
        CWTrack *t = _displayedTracks[ip.row];
        [[CWMusicStore sharedStore] toggleLikeTrack:t];
        [_tableView reloadRowsAtIndexPaths:@[ip] withRowAnimation:UITableViewRowAnimationNone];
    }
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    [_searchBar resignFirstResponder];
    CWTrack *t = _displayedTracks[indexPath.row];
    
    [[CWMusicStore sharedStore] addToHistory:t];
    [[CWPlayerManager sharedManager] playTrack:t inQueue:_displayedTracks];
    [self updateMiniPlayerState];
    
    CWNowPlayingViewController *npVC = [[CWNowPlayingViewController alloc] init];
    npVC.track = t;
    npVC.hidesBottomBarWhenPushed = YES;
    [self.navigationController pushViewController:npVC animated:YES];
}

- (void)nowPlayingTapped {
    CWTrack *target = [CWPlayerManager sharedManager].currentTrack ?: _displayedTracks.firstObject;
    if (!target) return;
    if (![CWPlayerManager sharedManager].currentTrack) {
        [[CWPlayerManager sharedManager] playTrack:target inQueue:_displayedTracks];
    }
    CWNowPlayingViewController *npVC = [[CWNowPlayingViewController alloc] init];
    npVC.track = target;
    npVC.hidesBottomBarWhenPushed = YES;
    [self.navigationController pushViewController:npVC animated:YES];
}

#pragma mark - CWPlayerDelegate

- (void)playerDidChangeState:(BOOL)isPlaying track:(CWTrack *)track {
    [self updateMiniPlayerState];
}

@end
