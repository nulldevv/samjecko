// WPNowPlayingViewController.m - Authentic skeuomorphic iOS 6 Now Playing deck.
#import "WPNowPlayingViewController.h"
#import "WPClient.h"
#import "WPTheme.h"
#import "WPCommon.h"
#import "WPVolumeSlider.h"
#import "WPRatingView.h"
#import "WPLyricsViewController.h"
#import "WPSettingsViewController.h"
#import <QuartzCore/QuartzCore.h>

@interface WPNowPlayingViewController () <WPRatingViewDelegate> {
    UIScrollView *_contentScrollView;

    UIImageView *_coverImageView;
    UIImageView *_reflectionImageView;
    UIView *_artContainerView;

    UILabel *_titleLabel;
    UILabel *_artistLabel;
    UILabel *_albumLabel;

    UISlider *_scrubberSlider;
    UILabel *_elapsedTimeLabel;
    UILabel *_remainingTimeLabel;
    BOOL _isScrubbing;

    WPRatingView *_ratingView;

    UIButton *_prevButton;
    UIButton *_playPauseButton;
    UIButton *_nextButton;

    UIButton *_shuffleButton;
    UIButton *_repeatButton;

    WPVolumeSlider *_volumeSlider;
    UIImageView *_volMinIcon;
    UIImageView *_volMaxIcon;

    UIBarButtonItem *_statusItem;
    UIBarButtonItem *_lyricsItem;
}
@end

@implementation WPNowPlayingViewController

- (void)viewDidLoad
{
    [super viewDidLoad];

    self.title = L(@"Now Playing");
    self.view.backgroundColor = [WPTheme charcoalColor];

    [self setupNavigationItems];
    [self setupSubviews];

    // Notification observers
    NSNotificationCenter *nc = [NSNotificationCenter defaultCenter];
    [nc addObserver:self selector:@selector(handleTrackUpdate) name:WPTrackDidChangeNotification object:nil];
    [nc addObserver:self selector:@selector(handleCoverUpdate) name:WPCoverArtDidChangeNotification object:nil];
    [nc addObserver:self selector:@selector(handleStatusUpdate) name:WPPlayerStatusDidChangeNotification object:nil];
    [nc addObserver:self selector:@selector(handleConnectionUpdate) name:WPConnectionStateDidChangeNotification object:nil];

    [self updateAll];
}

- (void)dealloc
{
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)viewWillAppear:(BOOL)animated
{
    [super viewWillAppear:animated];
    [self updateAll];
    [self.view setNeedsLayout];
}

- (void)setupNavigationItems
{
    _statusItem = [[UIBarButtonItem alloc] initWithTitle:L(@"Connecting...")
                                                   style:UIBarButtonItemStyleBordered
                                                  target:self
                                                  action:@selector(handleOpenSettings)];
    self.navigationItem.leftBarButtonItem = _statusItem;

    _lyricsItem = [[UIBarButtonItem alloc] initWithTitle:L(@"Lyrics")
                                                   style:UIBarButtonItemStyleBordered
                                                  target:self
                                                  action:@selector(handleOpenLyrics)];
    self.navigationItem.rightBarButtonItem = _lyricsItem;
}

- (void)setupSubviews
{
    _contentScrollView = [[UIScrollView alloc] initWithFrame:self.view.bounds];
    _contentScrollView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _contentScrollView.alwaysBounceVertical = YES;
    [self.view addSubview:_contentScrollView];

    // Container for artwork
    _artContainerView = [[UIView alloc] init];
    _artContainerView.backgroundColor = [UIColor clearColor];
    _artContainerView.userInteractionEnabled = YES;
    UITapGestureRecognizer *artTap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(handleOpenLyrics)];
    [_artContainerView addGestureRecognizer:artTap];
    [_contentScrollView addSubview:_artContainerView];

    _coverImageView = [[UIImageView alloc] init];
    _coverImageView.contentMode = UIViewContentModeScaleAspectFill;
    _coverImageView.clipsToBounds = YES;
    [WPTheme applyAlbumArtFrameToView:_coverImageView];
    [_artContainerView addSubview:_coverImageView];

    _reflectionImageView = [[UIImageView alloc] init];
    _reflectionImageView.contentMode = UIViewContentModeScaleAspectFill;
    _reflectionImageView.clipsToBounds = YES;
    _reflectionImageView.alpha = 0.35f;
    _reflectionImageView.transform = CGAffineTransformMakeScale(1.0, -1.0);
    [_artContainerView addSubview:_reflectionImageView];

    // Text Labels
    _titleLabel = [[UILabel alloc] init];
    _titleLabel.font = [UIFont boldSystemFontOfSize:18.0];
    _titleLabel.textColor = [WPTheme textPrimaryColor];
    _titleLabel.textAlignment = UITextAlignmentCenter;
    _titleLabel.backgroundColor = [UIColor clearColor];
    _titleLabel.shadowColor = [UIColor blackColor];
    _titleLabel.shadowOffset = CGSizeMake(0, 1);
    [_contentScrollView addSubview:_titleLabel];

    _artistLabel = [[UILabel alloc] init];
    _artistLabel.font = [UIFont boldSystemFontOfSize:15.0];
    _artistLabel.textColor = [WPTheme amberColor];
    _artistLabel.textAlignment = UITextAlignmentCenter;
    _artistLabel.backgroundColor = [UIColor clearColor];
    _artistLabel.shadowColor = [UIColor blackColor];
    _artistLabel.shadowOffset = CGSizeMake(0, 1);
    [_contentScrollView addSubview:_artistLabel];

    _albumLabel = [[UILabel alloc] init];
    _albumLabel.font = [UIFont systemFontOfSize:13.0];
    _albumLabel.textColor = [WPTheme textSecondaryColor];
    _albumLabel.textAlignment = UITextAlignmentCenter;
    _albumLabel.backgroundColor = [UIColor clearColor];
    _albumLabel.shadowColor = [UIColor blackColor];
    _albumLabel.shadowOffset = CGSizeMake(0, 1);
    [_contentScrollView addSubview:_albumLabel];

    // Scrubber
    _scrubberSlider = [[UISlider alloc] init];
    [_scrubberSlider setThumbImage:[WPTheme metallicSliderThumb] forState:UIControlStateNormal];
    [_scrubberSlider setThumbImage:[WPTheme metallicSliderThumb] forState:UIControlStateHighlighted];
    [_scrubberSlider setMinimumTrackImage:[WPTheme sliderTrackMinimum] forState:UIControlStateNormal];
    [_scrubberSlider setMaximumTrackImage:[WPTheme sliderTrackMaximum] forState:UIControlStateNormal];
    [_scrubberSlider addTarget:self action:@selector(handleScrubberTouchDown:) forControlEvents:UIControlEventTouchDown];
    [_scrubberSlider addTarget:self action:@selector(handleScrubberValueChanged:) forControlEvents:UIControlEventValueChanged];
    [_scrubberSlider addTarget:self action:@selector(handleScrubberTouchUp:) forControlEvents:UIControlEventTouchUpInside | UIControlEventTouchUpOutside];
    [_contentScrollView addSubview:_scrubberSlider];

    _elapsedTimeLabel = [[UILabel alloc] init];
    _elapsedTimeLabel.font = [UIFont systemFontOfSize:11.0];
    _elapsedTimeLabel.textColor = [WPTheme textSecondaryColor];
    _elapsedTimeLabel.textAlignment = UITextAlignmentLeft;
    _elapsedTimeLabel.backgroundColor = [UIColor clearColor];
    [_contentScrollView addSubview:_elapsedTimeLabel];

    _remainingTimeLabel = [[UILabel alloc] init];
    _remainingTimeLabel.font = [UIFont systemFontOfSize:11.0];
    _remainingTimeLabel.textColor = [WPTheme textSecondaryColor];
    _remainingTimeLabel.textAlignment = UITextAlignmentRight;
    _remainingTimeLabel.backgroundColor = [UIColor clearColor];
    [_contentScrollView addSubview:_remainingTimeLabel];

    // Rating
    _ratingView = [[WPRatingView alloc] initWithFrame:CGRectZero];
    _ratingView.delegate = self;
    [_contentScrollView addSubview:_ratingView];

    // Transport buttons
    _prevButton = [UIButton buttonWithType:UIButtonTypeCustom];
    [_prevButton setImage:[WPTheme playbackButtonWithSymbol:@"prev" size:CGSizeMake(42, 42) highlighted:NO] forState:UIControlStateNormal];
    [_prevButton setImage:[WPTheme playbackButtonWithSymbol:@"prev" size:CGSizeMake(42, 42) highlighted:YES] forState:UIControlStateHighlighted];
    [_prevButton addTarget:self action:@selector(handlePrev) forControlEvents:UIControlEventTouchUpInside];
    [_contentScrollView addSubview:_prevButton];

    _playPauseButton = [UIButton buttonWithType:UIButtonTypeCustom];
    [self updatePlayPauseButtonImage];
    [_playPauseButton addTarget:self action:@selector(handlePlayPause) forControlEvents:UIControlEventTouchUpInside];
    [_contentScrollView addSubview:_playPauseButton];

    _nextButton = [UIButton buttonWithType:UIButtonTypeCustom];
    [_nextButton setImage:[WPTheme playbackButtonWithSymbol:@"next" size:CGSizeMake(42, 42) highlighted:NO] forState:UIControlStateNormal];
    [_nextButton setImage:[WPTheme playbackButtonWithSymbol:@"next" size:CGSizeMake(42, 42) highlighted:YES] forState:UIControlStateHighlighted];
    [_nextButton addTarget:self action:@selector(handleNext) forControlEvents:UIControlEventTouchUpInside];
    [_contentScrollView addSubview:_nextButton];

    // Mode toggles
    _shuffleButton = [UIButton buttonWithType:UIButtonTypeCustom];
    _shuffleButton.titleLabel.font = [UIFont boldSystemFontOfSize:12.0];
    [_shuffleButton setTitle:@"Shuffle" forState:UIControlStateNormal];
    [_shuffleButton setBackgroundImage:[WPTheme glossyButtonWithColor:[WPTheme cardBackgroundColor] height:28 cornerRadius:6] forState:UIControlStateNormal];
    [_shuffleButton addTarget:self action:@selector(handleToggleShuffle) forControlEvents:UIControlEventTouchUpInside];
    [_contentScrollView addSubview:_shuffleButton];

    _repeatButton = [UIButton buttonWithType:UIButtonTypeCustom];
    _repeatButton.titleLabel.font = [UIFont boldSystemFontOfSize:12.0];
    [_repeatButton setTitle:@"Repeat" forState:UIControlStateNormal];
    [_repeatButton setBackgroundImage:[WPTheme glossyButtonWithColor:[WPTheme cardBackgroundColor] height:28 cornerRadius:6] forState:UIControlStateNormal];
    [_repeatButton addTarget:self action:@selector(handleCycleRepeat) forControlEvents:UIControlEventTouchUpInside];
    [_contentScrollView addSubview:_repeatButton];

    // Volume
    _volumeSlider = [[WPVolumeSlider alloc] init];
    [_volumeSlider addTarget:self action:@selector(handleVolumeChanged:) forControlEvents:UIControlEventValueChanged];
    [_contentScrollView addSubview:_volumeSlider];

    _volMinIcon = [[UIImageView alloc] init];
    _volMinIcon.contentMode = UIViewContentModeScaleAspectFit;
    [_contentScrollView addSubview:_volMinIcon];

    _volMaxIcon = [[UIImageView alloc] init];
    _volMaxIcon.contentMode = UIViewContentModeScaleAspectFit;
    [_contentScrollView addSubview:_volMaxIcon];
}

- (void)viewWillLayoutSubviews
{
    [super viewWillLayoutSubviews];

    CGFloat w = self.view.bounds.size.width;
    CGFloat h = self.view.bounds.size.height;
    BOOL isPad = WPIsPad();

    CGFloat margin = isPad ? 60.0 : 20.0;
    CGFloat contentW = w - 2 * margin;

    BOOL sideBySide = contentW >= 240.0 &&
        [[NSUserDefaults standardUserDefaults] boolForKey:WPSideBySideArtworkPreference];
    CGFloat artSize = isPad ? 340.0 : (h < 500 ? 170.0 : 210.0);
    if (sideBySide) {
        artSize = floor(MIN(contentW * (isPad ? 0.56 : 0.47), isPad ? 450.0 : 190.0));
    }
    CGFloat artY = isPad ? 30.0 : 12.0;

    CGFloat artX = sideBySide ? margin : (w - artSize) / 2.0;
    _artContainerView.frame = CGRectMake(artX, artY, artSize, artSize + 25.0);
    _coverImageView.frame = CGRectMake(0, 0, artSize, artSize);
    _reflectionImageView.frame = CGRectMake(0, artSize + 3, artSize, 20.0);

    CGFloat textX = sideBySide ? artX + artSize + (isPad ? 24.0 : 12.0) : margin;
    CGFloat textWidth = w - margin - textX;
    CGFloat titleHeight = sideBySide ? 44.0 : 22.0;
    CGFloat artistHeight = sideBySide ? 38.0 : 19.0;
    CGFloat textHeight = titleHeight + artistHeight + 21.0;
    CGFloat textY = sideBySide ? artY + floor(MAX(0.0, artSize - textHeight) / 2.0)
                              : artY + artSize + 16.0;

    _titleLabel.textAlignment = _artistLabel.textAlignment = _albumLabel.textAlignment =
        sideBySide ? UITextAlignmentLeft : UITextAlignmentCenter;
    _titleLabel.numberOfLines = _artistLabel.numberOfLines = sideBySide ? 2 : 1;
    _titleLabel.frame = CGRectMake(textX, textY, textWidth, titleHeight);
    _artistLabel.frame = CGRectMake(textX, CGRectGetMaxY(_titleLabel.frame) + 2.0, textWidth, artistHeight);
    _albumLabel.frame = CGRectMake(textX, CGRectGetMaxY(_artistLabel.frame) + 2.0, textWidth, 17.0);

    CGFloat curY = CGRectGetMaxY(_albumLabel.frame) + 3.0;
    if (sideBySide) {
        curY = MAX(curY, CGRectGetMaxY(_artContainerView.frame)) + 12.0;
    }

    // Scrubber
    CGFloat sliderW = contentW - 70.0;
    _elapsedTimeLabel.frame = CGRectMake(margin, curY + 2, 40.0, 16.0);
    _scrubberSlider.frame = CGRectMake(margin + 44.0, curY, sliderW, 20.0);
    _remainingTimeLabel.frame = CGRectMake(w - margin - 40.0, curY + 2, 40.0, 16.0);
    curY += 26.0;

    // Rating
    CGSize rSize = [_ratingView sizeThatFits:CGSizeZero];
    _ratingView.frame = CGRectMake((w - rSize.width) / 2.0, curY, rSize.width, rSize.height);
    curY += rSize.height + (isPad ? 16.0 : 10.0);

    // Transport buttons
    CGFloat btnSpacing = isPad ? 40.0 : 24.0;
    CGFloat playSize = isPad ? 64.0 : 54.0;
    CGFloat skipSize = isPad ? 48.0 : 42.0;

    _playPauseButton.frame = CGRectMake((w - playSize) / 2.0, curY, playSize, playSize);
    _prevButton.frame = CGRectMake(CGRectGetMinX(_playPauseButton.frame) - btnSpacing - skipSize,
                                  curY + (playSize - skipSize) / 2.0,
                                  skipSize, skipSize);
    _nextButton.frame = CGRectMake(CGRectGetMaxX(_playPauseButton.frame) + btnSpacing,
                                  curY + (playSize - skipSize) / 2.0,
                                  skipSize, skipSize);
    curY += playSize + (isPad ? 16.0 : 10.0);

    // Shuffle & Repeat
    CGFloat toggleW = isPad ? 110.0 : 85.0;
    CGFloat toggleH = 28.0;
    _shuffleButton.frame = CGRectMake(w / 2.0 - toggleW - 10.0, curY, toggleW, toggleH);
    _repeatButton.frame = CGRectMake(w / 2.0 + 10.0, curY, toggleW, toggleH);
    curY += toggleH + (isPad ? 20.0 : 12.0);

    // Volume
    CGFloat volW = isPad ? 380.0 : 240.0;
    _volumeSlider.frame = CGRectMake((w - volW) / 2.0, curY, volW, 24.0);
    curY += 34.0;

    _contentScrollView.contentSize = CGSizeMake(w, curY + 20.0);
}

#pragma mark - State Updaters

- (void)updateAll
{
    [self handleConnectionUpdate];
    [self handleTrackUpdate];
    [self handleCoverUpdate];
    [self handleStatusUpdate];
}

- (void)handleConnectionUpdate
{
    WPConnectionState state = [WPClient sharedClient].connectionState;
    switch (state) {
        case WPConnectionStateConnected:
            _statusItem.title = L(@"Connected");
            _statusItem.tintColor = [UIColor colorWithRed:0.1 green:0.75 blue:0.25 alpha:1.0];
            break;
        case WPConnectionStateConnecting:
        case WPConnectionStateHandshaking:
            _statusItem.title = L(@"Connecting...");
            _statusItem.tintColor = [WPTheme amberColor];
            break;
        case WPConnectionStateDisconnected:
        default:
            _statusItem.title = L(@"Disconnected");
            _statusItem.tintColor = [UIColor colorWithWhite:0.4 alpha:1.0];
            break;
    }
}

- (void)handleTrackUpdate
{
    WPTrack *track = [WPClient sharedClient].currentTrack;
    if (track) {
        _titleLabel.text = [track.title length] > 0 ? track.title : L(@"Unknown Title");
        _artistLabel.text = [track.artist length] > 0 ? track.artist : L(@"Unknown Artist");
        if ([track.album length] > 0 && [track.year length] > 0 && ![track.year isEqualToString:@"0"]) {
            _albumLabel.text = [NSString stringWithFormat:@"%@ (%@)", track.album, track.year];
        } else if ([track.album length] > 0) {
            _albumLabel.text = track.album;
        } else {
            _albumLabel.text = L(@"Unknown Album");
        }
        _ratingView.rating = track.rating;
    } else {
        _titleLabel.text = L(@"Not Playing");
        _artistLabel.text = @"";
        _albumLabel.text = @"";
        _ratingView.rating = 0;
    }
}

- (void)handleCoverUpdate
{
    WPTrack *track = [WPClient sharedClient].currentTrack;
    if (track && track.coverImage) {
        _coverImageView.image = track.coverImage;
        _reflectionImageView.image = track.coverImage;
        _reflectionImageView.hidden = NO;
    } else {
        _coverImageView.image = [UIImage imageNamed:@"Icon.png"];
        _reflectionImageView.image = nil;
        _reflectionImageView.hidden = YES;
    }
}

- (void)handleStatusUpdate
{
    WPPlayerStatus *status = [WPClient sharedClient].playerStatus;

    if (!_isScrubbing) {
        if (status.totalMs > 0) {
            _scrubberSlider.maximumValue = status.totalMs;
            _scrubberSlider.value = status.positionMs;
        } else {
            _scrubberSlider.maximumValue = 1.0;
            _scrubberSlider.value = 0.0;
        }
        _elapsedTimeLabel.text = [status formattedPosition];
        _remainingTimeLabel.text = [status formattedRemaining];
    }

    _volumeSlider.value = status.volume / 100.0f;

    [self updatePlayPauseButtonImage];

    // Update Shuffle button title & color
    if (status.shuffleState == WPShuffleStateShuffle) {
        [_shuffleButton setTitle:L(@"Shuffle: On") forState:UIControlStateNormal];
        [_shuffleButton setTitleColor:[WPTheme amberLightColor] forState:UIControlStateNormal];
    } else if (status.shuffleState == WPShuffleStateAutoDJ) {
        [_shuffleButton setTitle:L(@"Shuffle: Auto-DJ") forState:UIControlStateNormal];
        [_shuffleButton setTitleColor:[WPTheme amberLightColor] forState:UIControlStateNormal];
    } else {
        [_shuffleButton setTitle:L(@"Shuffle: Off") forState:UIControlStateNormal];
        [_shuffleButton setTitleColor:[WPTheme textSecondaryColor] forState:UIControlStateNormal];
    }

    // Update Repeat button title & color
    if (status.repeatMode == WPRepeatModeAll) {
        [_repeatButton setTitle:L(@"Repeat: All") forState:UIControlStateNormal];
        [_repeatButton setTitleColor:[WPTheme amberLightColor] forState:UIControlStateNormal];
    } else if (status.repeatMode == WPRepeatModeOne) {
        [_repeatButton setTitle:L(@"Repeat: One") forState:UIControlStateNormal];
        [_repeatButton setTitleColor:[WPTheme amberLightColor] forState:UIControlStateNormal];
    } else {
        [_repeatButton setTitle:L(@"Repeat: None") forState:UIControlStateNormal];
        [_repeatButton setTitleColor:[WPTheme textSecondaryColor] forState:UIControlStateNormal];
    }
}

- (void)updatePlayPauseButtonImage
{
    BOOL isPlaying = ([WPClient sharedClient].playerStatus.state == WPPlayStatePlaying);
    NSString *sym = isPlaying ? @"pause" : @"play";
    CGSize s = CGSizeMake(54, 54);
    [_playPauseButton setImage:[WPTheme playbackButtonWithSymbol:sym size:s highlighted:NO] forState:UIControlStateNormal];
    [_playPauseButton setImage:[WPTheme playbackButtonWithSymbol:sym size:s highlighted:YES] forState:UIControlStateHighlighted];
}

#pragma mark - Actions

- (void)handlePlayPause
{
    [[WPClient sharedClient] playPause];
}

- (void)handleNext
{
    [[WPClient sharedClient] next];
}

- (void)handlePrev
{
    [[WPClient sharedClient] previous];
}

- (void)handleToggleShuffle
{
    [[WPClient sharedClient] toggleShuffle];
}

- (void)handleCycleRepeat
{
    [[WPClient sharedClient] cycleRepeat];
}

- (void)handleVolumeChanged:(UISlider *)slider
{
    NSInteger vol = (NSInteger)roundf(slider.value * 100.0f);
    [[WPClient sharedClient] setVolume:vol];
}

- (void)handleScrubberTouchDown:(UISlider *)slider
{
    _isScrubbing = YES;
}

- (void)handleScrubberValueChanged:(UISlider *)slider
{
    NSInteger ms = (NSInteger)slider.value;
    NSInteger sec = ms / 1000;
    _elapsedTimeLabel.text = [NSString stringWithFormat:@"%ld:%02ld", (long)(sec / 60), (long)(sec % 60)];
}

- (void)handleScrubberTouchUp:(UISlider *)slider
{
    _isScrubbing = NO;
    NSInteger ms = (NSInteger)slider.value;
    [[WPClient sharedClient] seekToPosition:ms];
}

- (void)ratingView:(id)ratingView didChangeRating:(NSInteger)rating
{
    [[WPClient sharedClient] setRating:rating];
}

- (void)handleOpenLyrics
{
    WPLyricsViewController *vc = [[WPLyricsViewController alloc] init];
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:vc];
    nav.modalTransitionStyle = UIModalTransitionStyleFlipHorizontal;
    [self presentViewController:nav animated:YES completion:nil];
}

- (void)handleOpenSettings
{
    WPSettingsViewController *vc = [[WPSettingsViewController alloc] init];
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:vc];
    [self presentViewController:nav animated:YES completion:nil];
}

@end
