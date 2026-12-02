#import "CWNowPlayingViewController.h"
#import "CWIcons.h"
#import "NKNet.h"
#import <QuartzCore/QuartzCore.h>
#import <MediaPlayer/MediaPlayer.h>

@interface CWNowPlayingViewController () {
    UIView *_artworkCard;
    UIImageView *_artworkImageView;
    UIActivityIndicatorView *_bufferSpinner;
    UILabel *_titleLabel;
    UILabel *_artistLabel;
    UILabel *_statusLabel;
    UISlider *_scrubber;
    UILabel *_elapsedLabel;
    UILabel *_remainingLabel;
    UIButton *_playButton;
    UIButton *_prevButton;
    UIButton *_nextButton;
    UIButton *_likeBarButton;
    NSString *_loadedArtUrl;
    BOOL _isUserScrubbing;
}
@end

@implementation CWNowPlayingViewController

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = NSLocalizedString(@"NOW_PLAYING", nil);
    self.view.backgroundColor = [UIColor colorWithRed:0.14 green:0.12 blue:0.11 alpha:1.0];
    
    [CWPlayerManager sharedManager].delegate = self;
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(onPlayerStateNotification:)
                                                 name:CWPlayerStateChangedNotification
                                               object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(onPlayerProgressNotification:)
                                                 name:CWPlayerProgressNotification
                                               object:nil];
    
    [self setupUI];
    [self updateTrackInfo];
}

- (void)viewWillLayoutSubviews {
    [super viewWillLayoutSubviews];
    CGFloat w = self.view.bounds.size.width;
    CGFloat h = self.view.bounds.size.height;
    
    CGFloat artSize = MIN(w - 80.0, MAX(140.0, h - 220.0));
    CGFloat artY = 12.0;
    _artworkCard.frame = CGRectMake((w - artSize) / 2.0, artY, artSize, artSize);
    _artworkImageView.frame = _artworkCard.bounds;
    _bufferSpinner.center = CGPointMake(artSize / 2.0, artSize / 2.0);
    
    CGFloat textY = artY + artSize + 12.0;
    _titleLabel.frame = CGRectMake(16, textY, w - 32, 22);
    _artistLabel.frame = CGRectMake(16, textY + 22, w - 32, 18);
    _statusLabel.frame = CGRectMake(16, textY + 40, w - 32, 16);
    
    CGFloat scrubY = textY + 60.0;
    _scrubber.frame = CGRectMake(16, scrubY, w - 32, 24);
    _elapsedLabel.frame = CGRectMake(16, scrubY + 22, 60, 15);
    _remainingLabel.frame = CGRectMake(w - 76, scrubY + 22, 60, 15);
    
    CGFloat ctrlY = scrubY + 42.0;
    CGFloat playSize = 56.0;
    _playButton.frame = CGRectMake((w - playSize) / 2.0, ctrlY, playSize, playSize);
    _playButton.layer.cornerRadius = playSize / 2.0;
    _prevButton.frame = CGRectMake((w - playSize) / 2.0 - 68, ctrlY + 6, 44, 44);
    _nextButton.frame = CGRectMake((w - playSize) / 2.0 + playSize + 24, ctrlY + 6, 44, 44);
}

- (void)setupUI {
    CGFloat w = self.view.bounds.size.width;
    
    _likeBarButton = [UIButton buttonWithType:UIButtonTypeCustom];
    _likeBarButton.frame = CGRectMake(0, 0, 74, 30);
    _likeBarButton.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.25];
    _likeBarButton.layer.cornerRadius = 6.0;
    _likeBarButton.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.35].CGColor;
    _likeBarButton.layer.borderWidth = 1.0;
    _likeBarButton.titleLabel.font = [UIFont boldSystemFontOfSize:12.0];
    [_likeBarButton setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    [_likeBarButton addTarget:self action:@selector(toggleLikeTapped) forControlEvents:UIControlEventTouchUpInside];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithCustomView:_likeBarButton];
    
    // Large Album Art Card
    _artworkCard = [[UIView alloc] initWithFrame:CGRectMake(60, 12, 180, 180)];
    _artworkCard.backgroundColor = [UIColor colorWithRed:0.18 green:0.19 blue:0.22 alpha:1.0];
    _artworkCard.layer.cornerRadius = 12.0;
    _artworkCard.layer.borderColor = [UIColor colorWithRed:1.0 green:0.33 blue:0.0 alpha:0.7].CGColor;
    _artworkCard.layer.borderWidth = 2.0;
    _artworkCard.layer.masksToBounds = YES;
    
    _artworkImageView = [[UIImageView alloc] initWithFrame:_artworkCard.bounds];
    _artworkImageView.contentMode = UIViewContentModeScaleAspectFill;
    _artworkImageView.clipsToBounds = YES;
    _artworkImageView.image = [CWIcons placeholderArtwork:CGSizeMake(180, 180)];
    [_artworkCard addSubview:_artworkImageView];
    
    _bufferSpinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleWhiteLarge];
    _bufferSpinner.hidesWhenStopped = YES;
    [_artworkCard addSubview:_bufferSpinner];
    
    [self.view addSubview:_artworkCard];
    
    // Track Title
    _titleLabel = [[UILabel alloc] initWithFrame:CGRectMake(16, 204, w - 32, 22)];
    _titleLabel.backgroundColor = [UIColor clearColor];
    _titleLabel.textColor = [UIColor whiteColor];
    _titleLabel.font = [UIFont boldSystemFontOfSize:16.0];
    _titleLabel.textAlignment = (NSTextAlignment)1;
    [self.view addSubview:_titleLabel];
    
    // Artist
    _artistLabel = [[UILabel alloc] initWithFrame:CGRectMake(16, 226, w - 32, 18)];
    _artistLabel.backgroundColor = [UIColor clearColor];
    _artistLabel.textColor = [UIColor colorWithRed:1.0 green:0.45 blue:0.15 alpha:1.0];
    _artistLabel.font = [UIFont boldSystemFontOfSize:13.0];
    _artistLabel.textAlignment = (NSTextAlignment)1;
    [self.view addSubview:_artistLabel];
    
    // Stream Status
    _statusLabel = [[UILabel alloc] initWithFrame:CGRectMake(16, 244, w - 32, 16)];
    _statusLabel.backgroundColor = [UIColor clearColor];
    _statusLabel.textColor = [UIColor colorWithWhite:0.65 alpha:1.0];
    _statusLabel.font = [UIFont systemFontOfSize:11.0];
    _statusLabel.textAlignment = (NSTextAlignment)1;
    [self.view addSubview:_statusLabel];
    
    // Scrubber Slider
    _scrubber = [[UISlider alloc] initWithFrame:CGRectMake(16, 264, w - 32, 24)];
    _scrubber.minimumTrackTintColor = [UIColor colorWithRed:1.0 green:0.33 blue:0.0 alpha:1.0];
    [_scrubber addTarget:self action:@selector(scrubberChanged:) forControlEvents:UIControlEventValueChanged];
    [_scrubber addTarget:self action:@selector(scrubberTouchUp:) forControlEvents:UIControlEventTouchUpInside | UIControlEventTouchUpOutside];
    [self.view addSubview:_scrubber];
    
    // Elapsed & Remaining Time Labels
    _elapsedLabel = [[UILabel alloc] initWithFrame:CGRectMake(16, 286, 60, 15)];
    _elapsedLabel.backgroundColor = [UIColor clearColor];
    _elapsedLabel.textColor = [UIColor colorWithWhite:0.65 alpha:1.0];
    _elapsedLabel.font = [UIFont systemFontOfSize:11.0];
    _elapsedLabel.text = @"0:00";
    [self.view addSubview:_elapsedLabel];
    
    _remainingLabel = [[UILabel alloc] initWithFrame:CGRectMake(w - 76, 286, 60, 15)];
    _remainingLabel.backgroundColor = [UIColor clearColor];
    _remainingLabel.textColor = [UIColor colorWithWhite:0.65 alpha:1.0];
    _remainingLabel.font = [UIFont systemFontOfSize:11.0];
    _remainingLabel.textAlignment = (NSTextAlignment)2;
    _remainingLabel.text = @"-0:00";
    [self.view addSubview:_remainingLabel];
    
    // Transport Controls (Prev, Play/Pause, Next) using crisp vector images
    UIColor *white = [UIColor whiteColor];
    _playButton = [UIButton buttonWithType:UIButtonTypeCustom];
    _playButton.frame = CGRectMake((w - 56) / 2.0, 306, 56, 56);
    [_playButton setImage:[CWIcons pauseIcon:CGSizeMake(28, 28) color:white] forState:UIControlStateNormal];
    _playButton.backgroundColor = [UIColor colorWithRed:1.0 green:0.33 blue:0.0 alpha:1.0];
    _playButton.layer.cornerRadius = 28.0;
    _playButton.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.3].CGColor;
    _playButton.layer.borderWidth = 1.5;
    [_playButton addTarget:self action:@selector(playButtonTapped) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:_playButton];
    
    _prevButton = [UIButton buttonWithType:UIButtonTypeCustom];
    _prevButton.frame = CGRectMake((w - 56) / 2.0 - 68, 312, 44, 44);
    [_prevButton setImage:[CWIcons prevIcon:CGSizeMake(28, 28) color:white] forState:UIControlStateNormal];
    _prevButton.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.08];
    _prevButton.layer.cornerRadius = 22.0;
    [_prevButton addTarget:self action:@selector(prevButtonTapped) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:_prevButton];
    
    _nextButton = [UIButton buttonWithType:UIButtonTypeCustom];
    _nextButton.frame = CGRectMake((w - 56) / 2.0 + 80, 312, 44, 44);
    [_nextButton setImage:[CWIcons nextIcon:CGSizeMake(28, 28) color:white] forState:UIControlStateNormal];
    _nextButton.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.08];
    _nextButton.layer.cornerRadius = 22.0;
    [_nextButton addTarget:self action:@selector(nextButtonTapped) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:_nextButton];
}

- (void)toggleLikeTapped {
    CWTrack *t = [CWPlayerManager sharedManager].currentTrack ?: self.track;
    if (t) {
        [[CWMusicStore sharedStore] toggleLikeTrack:t];
        [self updateLikeButton];
    }
}

- (void)updateLikeButton {
    CWTrack *t = [CWPlayerManager sharedManager].currentTrack ?: self.track;
    BOOL liked = t ? [[CWMusicStore sharedStore] isTrackLiked:t] : NO;
    UIImage *heart = [CWIcons heartIconFilled:liked size:CGSizeMake(15, 15) color:[UIColor whiteColor]];
    [_likeBarButton setImage:heart forState:UIControlStateNormal];
    [_likeBarButton setTitle:liked ? NSLocalizedString(@"LIKED", nil) : NSLocalizedString(@"LIKE", nil) forState:UIControlStateNormal];
}

- (void)updateTrackInfo {
    CWPlayerManager *pm = [CWPlayerManager sharedManager];
    CWTrack *t = pm.currentTrack ?: self.track;
    if (t) {
        self.track = t;
        _titleLabel.text = t.title;
        _artistLabel.text = t.artist;
        NSTimeInterval dur = pm.duration > 0 ? pm.duration : t.duration;
        _scrubber.maximumValue = dur > 0 ? dur : 180.0;
        UIColor *white = [UIColor whiteColor];
        if (pm.isBuffering) {
            [_bufferSpinner startAnimating];
            _statusLabel.text = NSLocalizedString(@"BUFFERING_STREAM", nil);
            [_playButton setImage:[CWIcons pauseIcon:CGSizeMake(28, 28) color:white] forState:UIControlStateNormal];
        } else {
            [_bufferSpinner stopAnimating];
            _statusLabel.text = [NSString stringWithFormat:@"%@  •  %@", t.genre ?: @"CloudWave", [t formattedPlays]];
            UIImage *icon = pm.isPlaying ? [CWIcons pauseIcon:CGSizeMake(28, 28) color:white] : [CWIcons playIcon:CGSizeMake(28, 28) color:white];
            [_playButton setImage:icon forState:UIControlStateNormal];
        }
        [self updateLikeButton];

        NSString *hiResUrl = [t.artworkUrl stringByReplacingOccurrencesOfString:@"-large" withString:@"-t500x500"];
        if (hiResUrl.length > 0 && ![hiResUrl isEqualToString:_loadedArtUrl]) {
            _loadedArtUrl = hiResUrl;
            NKImage(hiResUrl, ^(UIImage *img) {
                if (img && [_loadedArtUrl isEqualToString:hiResUrl]) {
                    _artworkImageView.image = img;
                }
            });
        }
    }
}

- (void)onPlayerStateNotification:(NSNotification *)note {
    [self updateTrackInfo];
}

- (void)onPlayerProgressNotification:(NSNotification *)note {
    CWPlayerManager *pm = [CWPlayerManager sharedManager];
    [self playerDidUpdateProgress:pm.currentTime duration:pm.duration];
}

- (void)playButtonTapped {
    [[CWPlayerManager sharedManager] togglePlayPause];
}

- (void)prevButtonTapped {
    [[CWPlayerManager sharedManager] playPrevious];
}

- (void)nextButtonTapped {
    [[CWPlayerManager sharedManager] playNext];
}

- (void)scrubberChanged:(UISlider *)slider {
    _isUserScrubbing = YES;
    int cur = (int)slider.value;
    _elapsedLabel.text = [NSString stringWithFormat:@"%d:%02d", cur / 60, cur % 60];
}

- (void)scrubberTouchUp:(UISlider *)slider {
    _isUserScrubbing = NO;
    [[CWPlayerManager sharedManager] seekToTime:slider.value];
}

#pragma mark - CWPlayerDelegate

- (void)playerDidUpdateProgress:(NSTimeInterval)current duration:(NSTimeInterval)duration {
    if (!_isUserScrubbing) {
        if (duration > 0) _scrubber.maximumValue = duration;
        _scrubber.value = current;
        int cur = (int)current;
        _elapsedLabel.text = [NSString stringWithFormat:@"%d:%02d", cur / 60, cur % 60];
        int rem = (int)(duration - current);
        if (rem < 0) rem = 0;
        _remainingLabel.text = [NSString stringWithFormat:@"-%d:%02d", rem / 60, rem % 60];
    }
}

- (void)playerDidChangeState:(BOOL)isPlaying track:(CWTrack *)track {
    [self updateTrackInfo];
}

@end
