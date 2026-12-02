#import "VBApp.h"
#import "CVCommon.h"
#import "CVHTTP.h"
#import "CVImageLoader.h"
#import "CVMediaProxy.h"
#import "CVPlayback.h"
#import "CVSettings.h"
#import "CVTLSSocket.h"
#import "CVUtils.h"
#import "VBAPI.h"
#import "VBSubtitles.h"
#import <AVFoundation/AVFoundation.h>
#import <MediaPlayer/MediaPlayer.h>
#import <QuartzCore/QuartzCore.h>
#import <dlfcn.h>

static UIColor *VBRed(void) {
  return [UIColor colorWithRed:.65 green:.12 blue:.13 alpha:1];
}
static void VBAlert(NSString *message) {
  [[[UIAlertView alloc] initWithTitle:@"Vidbox"
                              message:message
                             delegate:nil
                    cancelButtonTitle:VBText(@"OK", @"OK")
                    otherButtonTitles:nil] show];
}
static UIImage *VBGradient(CGSize size, UIColor *top, UIColor *bottom) {
  UIGraphicsBeginImageContextWithOptions(size, NO, 0);
  CGContextRef c = UIGraphicsGetCurrentContext();
  CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
  CGGradientRef g = CGGradientCreateWithColors(
      space,
      (__bridge CFArrayRef)
          @[ (__bridge id)top.CGColor, (__bridge id)bottom.CGColor ],
      NULL);
  CGContextDrawLinearGradient(c, g, CGPointZero, CGPointMake(0, size.height),
                              0);
  CGGradientRelease(g);
  CGColorSpaceRelease(space);
  UIImage *image = UIGraphicsGetImageFromCurrentImageContext();
  UIGraphicsEndImageContext();
  return image;
}
static void VBDiagnostic(NSDictionary *fields) {
  if (![[NSFileManager defaultManager]
          fileExistsAtPath:@"/tmp/vidbox-enable-testing"])
    return;
  NSMutableDictionary *d =
      [[[NSDictionary alloc]
          initWithContentsOfFile:@"/tmp/vidbox-diagnostics.plist"] mutableCopy]
          ?: [NSMutableDictionary dictionary];
  [d addEntriesFromDictionary:fields];
  [d writeToFile:@"/tmp/vidbox-diagnostics.plist" atomically:YES];
}

@interface VBPlayer : MPMoviePlayerViewController <UIActionSheetDelegate>
@property(nonatomic, strong) NSDictionary *item;
@property(nonatomic, strong) NSTimer *clock;
@property(nonatomic, copy) NSArray *subtitleTracks;
@property(nonatomic, copy) NSString *subtitleReferer;
@property(nonatomic, strong) UIButton *subtitleButton;
@property(nonatomic, strong) UILabel *subtitleLabel;
@property(nonatomic, strong) VBSubtitles *subtitles;
@property(nonatomic, strong) NSTimer *subtitleClock;
@property(nonatomic, strong) CVHTTPTask *subtitleTask;
@property(nonatomic, weak) UIActionSheet *subtitleSheet;
@property(nonatomic) BOOL resumed;
@property(nonatomic) BOOL failed;
- (void)showSubtitleChoices;
- (void)selectSubtitleTrack:(NSDictionary *)track;
@end
@implementation VBPlayer
- (void)viewDidLoad {
  [super viewDidLoad];
  [[NSNotificationCenter defaultCenter]
      addObserver:self
         selector:@selector(finished:)
             name:MPMoviePlayerPlaybackDidFinishNotification
           object:self.moviePlayer];
  self.moviePlayer.shouldAutoplay = YES;
  self.moviePlayer.allowsAirPlay = YES;
  if (self.subtitleTracks.count) {
    self.subtitleLabel = [UILabel new];
    self.subtitleLabel.numberOfLines = 3;
    self.subtitleLabel.textAlignment = UITextAlignmentCenter;
    self.subtitleLabel.font = [UIFont boldSystemFontOfSize:CVIsPad() ? 24 : 17];
    self.subtitleLabel.backgroundColor = [UIColor colorWithWhite:0 alpha:.75];
    self.subtitleLabel.textColor = [UIColor whiteColor];
    self.subtitleLabel.hidden = YES;
    self.subtitleLabel.userInteractionEnabled = NO;
    [self.moviePlayer.view addSubview:self.subtitleLabel];

    self.subtitleButton = [UIButton buttonWithType:UIButtonTypeRoundedRect];
    [self.subtitleButton setTitle:@"CC" forState:UIControlStateNormal];
    self.subtitleButton.accessibilityLabel = VBText(@"Titulky", @"Subtitles");
    self.subtitleButton.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleBottomMargin;
    [self.subtitleButton addTarget:self action:@selector(showSubtitleChoices) forControlEvents:UIControlEventTouchUpInside];
    [self.moviePlayer.view addSubview:self.subtitleButton];
    for (NSDictionary *track in self.subtitleTracks) {
      if ([track[@"default"] boolValue]) {
        [self selectSubtitleTrack:track];
        break;
      }
    }
  }
  self.clock = [NSTimer scheduledTimerWithTimeInterval:1
                                                target:self
                                              selector:@selector(tick)
                                              userInfo:nil
                                               repeats:YES];
  [UIApplication sharedApplication].idleTimerDisabled = YES;
}
- (void)viewDidLayoutSubviews {
  [super viewDidLayoutSubviews];
  CGSize size = self.moviePlayer.view.bounds.size;
  self.subtitleButton.frame = CGRectMake(MAX(8, size.width - 56), 8, 48, 34);
  [self renderSubtitle];
}
- (void)renderSubtitle {
  if (!self.subtitles)
    return;
  NSString *text = [self.subtitles textAtTime:self.moviePlayer.currentPlaybackTime];
  self.subtitleLabel.hidden = !text.length;
  if (!text.length)
    return;
  self.subtitleLabel.text = text;
  CGSize bounds = self.moviePlayer.view.bounds.size;
  CGSize size = [self.subtitleLabel sizeThatFits:CGSizeMake(bounds.width * .9 - 12, CGFLOAT_MAX)];
  CGFloat width = MIN(bounds.width * .9, ceil(size.width) + 12);
  CGFloat height = MIN(ceil(size.height) + 8, ceil(self.subtitleLabel.font.lineHeight * 3) + 8);
  self.subtitleLabel.frame = CGRectMake((bounds.width - width) / 2, MAX(0, bounds.height - height - 54), width, height);
}
- (void)showSubtitleChoices {
  UIActionSheet *sheet = [[UIActionSheet alloc] initWithTitle:VBText(@"Titulky", @"Subtitles")
       delegate:self cancelButtonTitle:nil destructiveButtonTitle:nil otherButtonTitles:nil];
  [sheet addButtonWithTitle:VBText(@"Vypnout titulky", @"Subtitles Off")];
  for (NSDictionary *track in self.subtitleTracks)
    [sheet addButtonWithTitle:track[@"name"]];
  sheet.cancelButtonIndex = [sheet addButtonWithTitle:VBText(@"Zrušit", @"Cancel")];
  self.subtitleSheet = sheet;
  if (CVIsPad())
    [sheet showFromRect:self.subtitleButton.frame inView:self.moviePlayer.view animated:YES];
  else
    [sheet showInView:self.moviePlayer.view];
}
- (void)actionSheet:(UIActionSheet *)sheet clickedButtonAtIndex:(NSInteger)index {
  if (index == 0)
    [self selectSubtitleTrack:nil];
  else if (index > 0 && (NSUInteger)index <= self.subtitleTracks.count)
    [self selectSubtitleTrack:self.subtitleTracks[index - 1]];
}
- (void)selectSubtitleTrack:(NSDictionary *)track {
  [self.subtitleTask cancel];
  self.subtitleTask = nil;
  [self.subtitleClock invalidate];
  self.subtitleClock = nil;
  self.subtitles = nil;
  self.subtitleLabel.hidden = YES;
  VBDiagnostic(@{@"subtitleLoaded": @NO, @"subtitleText": @""});
  if (!track)
    return;
  __weak VBPlayer *weakSelf = self;
  self.subtitleTask = [CVHTTP get:track[@"url"] headers:@{@"User-Agent": @"Mozilla/5.0", @"Referer": self.subtitleReferer ?: @"https://vidbox.cx/"}
    completion:^(NSInteger status, NSData *body, NSDictionary *headers, NSError *error) {
      VBPlayer *player = weakSelf;
      if (!player)
        return;
      player.subtitleTask = nil;
      if (!error && status >= 200 && status < 300)
        player.subtitles = [VBSubtitles subtitlesFromData:body];
      VBDiagnostic(@{@"subtitleLoaded": @(player.subtitles != nil), @"subtitleName": track[@"name"]});
      if (!player.subtitles) {
        VBAlert(VBText(@"Titulky se nepodařilo načíst.", @"Could not load subtitles."));
        return;
      }
      player.subtitleClock = [NSTimer scheduledTimerWithTimeInterval:.2 target:player selector:@selector(renderSubtitle) userInfo:nil repeats:YES];
      [player renderSubtitle];
    }];
}
- (void)tick {
  MPMoviePlayerController *p = self.moviePlayer;
  NSString *key = self.item[@"playKey"] ?: self.item[@"url"];
  if (!self.resumed && p.duration > 0) {
    self.resumed = YES;
    NSTimeInterval position = [CVSettings resumePositionForVideo:key];
    if (position > 5 && position < p.duration - 15)
      p.currentPlaybackTime = position;
  }
  if (p.currentPlaybackTime > 0 && isfinite(p.currentPlaybackTime))
    [CVSettings setResumePosition:p.currentPlaybackTime forVideo:key];
  VBDiagnostic(@{
    @"playbackState" : @(p.playbackState),
    @"loadState" : @(p.loadState),
    @"time" : @(isfinite(p.currentPlaybackTime) ? p.currentPlaybackTime : 0),
    @"duration" : @(isfinite(p.duration) ? p.duration : 0),
    @"width" : @(p.naturalSize.width),
    @"height" : @(p.naturalSize.height),
    @"subtitleText" : self.subtitleLabel.hidden ? @"" : self.subtitleLabel.text ?: @""
  });
}
- (void)finished:(NSNotification *)n {
  NSNumber *reason =
      n.userInfo[MPMoviePlayerPlaybackDidFinishReasonUserInfoKey];
  if (reason.integerValue == MPMovieFinishReasonPlaybackError && !self.failed) {
    self.failed = YES;
    NSError *e = n.userInfo[@"error"];
    VBDiagnostic(
        @{@"playerError" : e.localizedDescription ?: @"Playback failed"});
    [self dismissMoviePlayerViewControllerAnimated];
    VBAlert(VBText(@"Video se nepodařilo přehrát. Zkuste jiný zdroj; některé "
                   @"formáty staré iOS nepodporuje.",
                   @"Could not play this video. Try another source; some "
                   @"formats are not supported by classic iOS."));
  }
}
- (void)viewDidDisappear:(BOOL)animated {
  [super viewDidDisappear:animated];
  [self tick];
  [self.clock invalidate];
  self.clock = nil;
  [self.subtitleClock invalidate];
  self.subtitleClock = nil;
  [self.subtitleTask cancel];
  self.subtitleTask = nil;
  [self.moviePlayer stop];
  [UIApplication sharedApplication].idleTimerDisabled = NO;
}
- (void)dealloc {
  [[NSNotificationCenter defaultCenter] removeObserver:self];
  [self.clock invalidate];
  [self.subtitleClock invalidate];
  [self.subtitleTask cancel];
}
@end

// Use AVPlayer for HLS titles that expose selectable subtitle renditions.
// MPMoviePlayer does not provide an API for choosing those renditions.
@interface VBHLSPlayer : UIViewController <UIActionSheetDelegate>
@property(nonatomic, strong) AVPlayer *player;
@property(nonatomic, strong) AVPlayerLayer *surface;
@property(nonatomic, strong) AVMediaSelectionGroup *captions;
@property(nonatomic, strong) UIToolbar *toolbar;
@property(nonatomic, strong) UIBarButtonItem *captionsButton;
@property(nonatomic, strong) UIBarButtonItem *playButton;
@property(nonatomic, strong) UISlider *position;
@property(nonatomic, weak) UIActionSheet *subtitleSheet;
@property(nonatomic, strong) NSTimer *clock;
@property(nonatomic, copy) NSString *resumeKey;
@property(nonatomic) BOOL ready;
@property(nonatomic) BOOL playing;
@property(nonatomic) BOOL savedIdleTimer;
- (void)showSubtitleChoices;
@end

@implementation VBHLSPlayer
- (void)viewDidLoad {
  [super viewDidLoad];
  self.view.backgroundColor = [UIColor blackColor];
  self.surface = [AVPlayerLayer playerLayerWithPlayer:self.player];
  [self.view.layer addSublayer:self.surface];
  self.position = [UISlider new];
  self.position.enabled = NO;
  [self.position addTarget:self action:@selector(seek) forControlEvents:UIControlEventValueChanged];
  self.position.continuous = NO;
  [self.view addSubview:self.position];

  self.toolbar = [UIToolbar new];
  self.toolbar.barStyle = UIBarStyleBlack;
  UIBarButtonItem *done = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemDone
      target:self action:@selector(close)];
  UIBarButtonItem *space = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemFlexibleSpace
      target:nil action:NULL];
  self.captionsButton = [[UIBarButtonItem alloc] initWithTitle:@"CC" style:UIBarButtonItemStyleBordered
      target:self action:@selector(showSubtitleChoices)];
  self.captionsButton.accessibilityLabel = VBText(@"Titulky", @"Subtitles");
  self.captionsButton.enabled = NO;
  self.playButton = [[UIBarButtonItem alloc] initWithTitle:VBText(@"Pauza", @"Pause")
      style:UIBarButtonItemStyleBordered target:self action:@selector(togglePlayback)];
  self.toolbar.items = @[done, space, self.playButton, self.captionsButton];
  [self.view addSubview:self.toolbar];
  [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(playbackEnded:)
      name:AVPlayerItemDidPlayToEndTimeNotification object:self.player.currentItem];
}
- (void)viewDidAppear:(BOOL)animated {
  [super viewDidAppear:animated];
  self.savedIdleTimer = [UIApplication sharedApplication].idleTimerDisabled;
  [UIApplication sharedApplication].idleTimerDisabled = YES;
  [self.player play];
  self.playing = YES;
  self.clock = [NSTimer scheduledTimerWithTimeInterval:.25 target:self selector:@selector(tick) userInfo:nil repeats:YES];
}
- (void)viewDidLayoutSubviews {
  [super viewDidLayoutSubviews];
  CGRect bounds = self.view.bounds;
  CGFloat height = CGRectGetHeight(bounds);
  CGFloat width = CGRectGetWidth(bounds);
  self.surface.frame = CGRectMake(0, 0, width, MAX(0, height - 76));
  self.position.frame = CGRectMake(12, height - 76, MAX(0, width - 24), 32);
  self.toolbar.frame = CGRectMake(0, height - 44, width, 44);
}
- (void)close {
  [self dismissViewControllerAnimated:YES completion:nil];
}
- (void)togglePlayback {
  self.playing = !self.playing;
  if (self.playing) [self.player play];
  else [self.player pause];
  self.playButton.title = self.playing ? VBText(@"Pauza", @"Pause") : VBText(@"Přehrát", @"Play");
}
- (void)seek {
  [self.player seekToTime:CMTimeMakeWithSeconds(self.position.value, 600)];
}
- (void)playbackEnded:(NSNotification *)notification {
  if (self.playing) [self togglePlayback];
  [self.player seekToTime:kCMTimeZero];
}
- (void)tick {
  AVPlayerItem *item = self.player.currentItem;
  if (item.status == AVPlayerItemStatusFailed) {
    VBDiagnostic(@{@"playerError": item.error.localizedDescription ?: @"Playback failed"});
    [self.clock invalidate];
    [self close];
    VBAlert(VBText(@"Video se nepodařilo přehrát. Zkuste jiný zdroj.", @"Could not play this video. Try another source."));
    return;
  }
  double duration = CMTimeGetSeconds(item.duration);
  double time = CMTimeGetSeconds(item.currentTime);
  if (!self.ready && item.status == AVPlayerItemStatusReadyToPlay) {
    self.ready = YES;
    self.captions = [item.asset mediaSelectionGroupForMediaCharacteristic:AVMediaCharacteristicLegible];
    self.captionsButton.enabled = self.captions.options.count > 0;
    double resume = [CVSettings resumePositionForVideo:self.resumeKey];
    if (resume > 5 && isfinite(duration) && resume < duration - 15)
      [self.player seekToTime:CMTimeMakeWithSeconds(resume, 600)];
  }
  self.position.enabled = isfinite(duration) && duration > 0;
  if (self.position.enabled && !self.position.tracking) {
    self.position.maximumValue = duration;
    self.position.value = isfinite(time) ? time : 0;
  }
  VBDiagnostic(@{@"time": @(isfinite(time) ? time : 0), @"duration": @(isfinite(duration) ? duration : 0),
      @"nativeSubtitleOptions": @(self.captions.options.count), @"nativeVideoVisible": @(self.surface.readyForDisplay)});
}
- (NSString *)titleForSubtitle:(AVMediaSelectionOption *)option {
  NSString *language = [option.locale objectForKey:NSLocaleLanguageCode];
  return [[NSLocale currentLocale] displayNameForKey:NSLocaleLanguageCode value:language ?: @""] ?:
      VBText(@"Titulky", @"Subtitles");
}
- (void)showSubtitleChoices {
  if (!self.captions.options.count) return;
  UIActionSheet *sheet = [[UIActionSheet alloc] initWithTitle:VBText(@"Titulky", @"Subtitles")
      delegate:self cancelButtonTitle:nil destructiveButtonTitle:nil otherButtonTitles:nil];
  if (self.captions.allowsEmptySelection)
    [sheet addButtonWithTitle:VBText(@"Vypnout titulky", @"Subtitles Off")];
  for (AVMediaSelectionOption *option in self.captions.options)
    [sheet addButtonWithTitle:[self titleForSubtitle:option]];
  sheet.cancelButtonIndex = [sheet addButtonWithTitle:VBText(@"Zrušit", @"Cancel")];
  self.subtitleSheet = sheet;
  if (CVIsPad()) [sheet showFromBarButtonItem:self.captionsButton animated:YES];
  else [sheet showInView:self.view];
}
- (void)actionSheet:(UIActionSheet *)sheet clickedButtonAtIndex:(NSInteger)index {
  if (index < 0 || index >= sheet.cancelButtonIndex) return;
  NSInteger optionIndex = index - self.captions.allowsEmptySelection;
  AVMediaSelectionOption *option = optionIndex < 0 ? nil : self.captions.options[optionIndex];
  [self.player.currentItem selectMediaOption:option inMediaSelectionGroup:self.captions];
  VBDiagnostic(@{@"nativeSubtitleSelection": option ? [self titleForSubtitle:option] : @""});
}
- (void)viewDidDisappear:(BOOL)animated {
  [super viewDidDisappear:animated];
  double time = CMTimeGetSeconds(self.player.currentTime);
  if (isfinite(time) && time > 0)
    [CVSettings setResumePosition:time forVideo:self.resumeKey];
  [self.clock invalidate];
  self.clock = nil;
  [self.player pause];
  [UIApplication sharedApplication].idleTimerDisabled = self.savedIdleTimer;
}
- (void)dealloc {
  [[NSNotificationCenter defaultCenter] removeObserver:self];
}
@end

@interface VBChoice : UITableViewController
@property(nonatomic, strong) NSArray *entries;
@property(nonatomic, copy) void (^choose)(NSDictionary *);
@end
@implementation VBChoice
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s {
  return self.entries.count;
}
- (UITableViewCell *)tableView:(UITableView *)t
         cellForRowAtIndexPath:(NSIndexPath *)p {
  UITableViewCell *c =
      [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault
                             reuseIdentifier:nil];
  c.textLabel.text = CVDict(self.entries[p.row])[@"name"] ?: @"Video";
  c.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
  return c;
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)p {
  NSDictionary *entry = self.entries[p.row];
  void (^block)(NSDictionary *) = self.choose;
  [self.navigationController popViewControllerAnimated:NO];
  if (block)
    block(entry);
}
@end

@interface VBList
    : UITableViewController <UISearchBarDelegate, UIActionSheetDelegate>
@property(nonatomic, copy) NSString *path;
@property(nonatomic, copy) NSString *next;
@property(nonatomic, copy) NSString *libraryKey;
@property(nonatomic, strong) NSMutableArray *items;
@property(nonatomic, strong) CVHTTPTask *task;
@property(nonatomic, strong) UILabel *status;
@property(nonatomic, strong) id pullRefresh;
@property(nonatomic) BOOL loading;
@property(nonatomic) BOOL search;
@property(nonatomic, strong) NSDictionary *item;
@property(nonatomic, strong) NSDictionary *detail;
@property(nonatomic, strong) NSDictionary *playing;
@property(nonatomic, strong) NSArray *choices;
@property(nonatomic, strong) NSArray *sources;
@property(nonatomic, strong) VBPlayer *player;
@property(nonatomic, weak) VBHLSPlayer *hlsPlayer;
@property(nonatomic) BOOL testMode;
@property(nonatomic) BOOL forceLegacyRefresh;
- (void)load:(BOOL)more;
- (void)startProviders:(NSArray *)providers;
- (void)playSource:(NSDictionary *)source;
@end

@implementation VBList
- (id)init {
  if ((self = [super initWithStyle:UITableViewStylePlain]))
    self.items = [NSMutableArray array];
  return self;
}
- (void)viewDidLoad {
  [super viewDidLoad];
  self.tableView.backgroundColor = [UIColor colorWithRed:.93
                                                   green:.92
                                                    blue:.89
                                                   alpha:1];
  self.tableView.separatorColor = [UIColor colorWithWhite:.73 alpha:1];
  self.navigationItem.backBarButtonItem =
      [[UIBarButtonItem alloc] initWithTitle:VBText(@"Zpět", @"Back")
                                       style:UIBarButtonItemStyleBordered
                                      target:nil
                                      action:nil];
  self.status = [[UILabel alloc]
      initWithFrame:CGRectMake(12, 0, self.view.bounds.size.width - 24, 60)];
  self.status.autoresizingMask = UIViewAutoresizingFlexibleWidth;
  self.status.backgroundColor = [UIColor clearColor];
  self.status.textAlignment = UITextAlignmentCenter;
  self.status.numberOfLines = 3;
  self.status.font = [UIFont systemFontOfSize:14];
  self.status.textColor = [UIColor darkGrayColor];
  self.tableView.tableFooterView = self.status;
  Class refreshClass=NSClassFromString(@"UIRefreshControl");
  if(!self.forceLegacyRefresh && refreshClass && [self respondsToSelector:@selector(setRefreshControl:)]) {
    self.pullRefresh=[[refreshClass alloc] init];
    [self.pullRefresh addTarget:self action:@selector(refresh) forControlEvents:UIControlEventValueChanged];
    [self performSelector:@selector(setRefreshControl:) withObject:self.pullRefresh];
  } else if(!self.item && !self.libraryKey) {
    self.navigationItem.leftBarButtonItem=[[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemRefresh target:self action:@selector(refresh)];
  }
  if (self.search) {
    UISearchBar *bar = [[UISearchBar alloc]
        initWithFrame:CGRectMake(0, 0, self.view.bounds.size.width, 44)];
    bar.delegate = self;
    bar.tintColor = VBRed();
    bar.placeholder = VBText(@"Film nebo seriál", @"Movie or TV series");
    self.tableView.tableHeaderView = bar;
    self.status.text = VBText(@"Zadejte název filmu nebo seriálu.",
                              @"Search for a movie or a TV series.");
  }
  if (self.item) {
    self.title = self.item[@"title"];
    self.navigationItem.rightBarButtonItem =
        [[UIBarButtonItem alloc] initWithTitle:VBText(@"Uložit", @"Save")
                                         style:UIBarButtonItemStyleBordered
                                        target:self
                                        action:@selector(favorite)];
  }
  if (self.libraryKey) {
    UISegmentedControl *tabs = [[UISegmentedControl alloc] initWithItems:@[
      VBText(@"Oblíbené", @"Watchlist"), VBText(@"Historie", @"History")
    ]];
    tabs.selectedSegmentIndex = 0;
    tabs.segmentedControlStyle = UISegmentedControlStyleBar;
    tabs.tintColor = VBRed();
    [tabs addTarget:self
                  action:@selector(libraryChanged:)
        forControlEvents:UIControlEventValueChanged];
    self.navigationItem.titleView = tabs;
    self.navigationItem.rightBarButtonItem =
        [[UIBarButtonItem alloc] initWithTitle:VBText(@"Upravit", @"Edit")
                                         style:UIBarButtonItemStyleBordered
                                        target:self
                                        action:@selector(editLibrary)];
  }
  if (self.item || self.path)
    [self load:NO];
}
- (void)viewWillAppear:(BOOL)animated {
  [super viewWillAppear:animated];
  if (self.libraryKey)
    [self load:NO];
  if (self.item)
    [self updateFavorite];
}
- (void)didRotateFromInterfaceOrientation:(UIInterfaceOrientation)from {
  [super didRotateFromInterfaceOrientation:from];
  [self.tableView reloadData];
}
- (void)updateFavorite {
  self.navigationItem.rightBarButtonItem.title =
      [VBAPI contains:self.item key:@"VBWatchlist"]
          ? VBText(@"Uloženo", @"Saved")
          : VBText(@"Uložit", @"Save");
}
- (void)favorite {
  [VBAPI toggle:self.item key:@"VBWatchlist"];
  [self updateFavorite];
}
- (void)libraryChanged:(UISegmentedControl *)sender {
  self.libraryKey = sender.selectedSegmentIndex ? @"VBHistory" : @"VBWatchlist";
  [self setEditing:NO animated:YES];
  [self load:NO];
}
- (void)editLibrary {
  [self setEditing:!self.editing animated:YES];
}
- (BOOL)tableView:(UITableView *)t canEditRowAtIndexPath:(NSIndexPath *)p {
  return self.libraryKey.length > 0;
}
- (void)tableView:(UITableView *)t
    commitEditingStyle:(UITableViewCellEditingStyle)style
     forRowAtIndexPath:(NSIndexPath *)p {
  if (style == UITableViewCellEditingStyleDelete && p.row < self.items.count) {
    [VBAPI toggle:self.items[p.row] key:self.libraryKey];
    [self load:NO];
  }
}
- (void)refresh {
  [self load:NO];
}
- (void)load:(BOOL)more {
  if (self.loading && more)
    return;
  [self.task cancel];
  self.loading = YES;
  self.status.text = VBText(@"Načítání…", @"Loading…");
  if (self.libraryKey) {
    self.items = [[VBAPI library:self.libraryKey] mutableCopy];
    self.loading = NO;
    [self finish:nil];
    return;
  }
  __weak VBList *weak = self;
  if (self.item) {
    self.task = [VBAPI detail:self.item
                   completion:^(NSDictionary *detail, NSError *error) {
                     VBList *s = weak;
                     if (!s)
                       return;
                     s.loading = NO;
                     if (detail)
                       s.detail = detail;
                     [s finish:error];
                     VBDiagnostic(@{
                       @"detailLoaded" : @(detail != nil),
                       @"episodes" : @(CVArr(detail[@"episodes"]).count),
                       @"providers" : @(CVArr(detail[@"providers"]).count)
                     });
                   }];
    return;
  }
  NSString *url = more ? self.next : self.path;
  if (!url.length) {
    self.loading = NO;
    [self finish:nil];
    return;
  }
  self.task = [VBAPI catalog:url
                  completion:^(NSArray *items, NSString *next, NSError *error) {
                    VBList *s = weak;
                    if (!s)
                      return;
                    s.loading = NO;
                    if (!error) {
                      if (!more)
                        [s.items removeAllObjects];
                      for (NSDictionary *item in items) {
                        BOOL had = NO;
                        for (NSDictionary *old in s.items)
                          if ([old[@"url"] isEqual:item[@"url"]]) {
                            had = YES;
                            break;
                          }
                        if (!had)
                          [s.items addObject:item];
                      }
                      s.next = next;
                    }
                    [s finish:error];
                    VBDiagnostic(@{
                      @"catalogLoaded" : @(!error),
                      @"catalogCount" : @(s.items.count),
                      @"hasNext" : @(next.length > 0)
                    });
                  }];
}
- (void)finish:(NSError *)error {
  if([self.pullRefresh respondsToSelector:@selector(endRefreshing)]) [self.pullRefresh performSelector:@selector(endRefreshing)];
  self.status.text =
      error.localizedDescription
          ?: (self.next.length
                  ? VBText(@"Další výsledky", @"More results")
                  : (self.items.count || self.detail
                         ? @""
                         : VBText(
                               @"Žádné položky. Seznam obnovíte tažením dolů.",
                               @"No items. Pull down to refresh.")));
  if (!self.item && self.next.length && !error) {
    UIButton *more = [UIButton buttonWithType:UIButtonTypeRoundedRect];
    more.frame = CGRectMake(0, 0, self.view.bounds.size.width, 48);
    [more setTitle:VBText(@"Načíst další", @"Load more")
          forState:UIControlStateNormal];
    [more addTarget:self
                  action:@selector(more)
        forControlEvents:UIControlEventTouchUpInside];
    self.tableView.tableFooterView = more;
  } else
    self.tableView.tableFooterView = self.status;
  [self.tableView reloadData];
}
- (void)more {
  [self load:YES];
}
- (void)searchBarSearchButtonClicked:(UISearchBar *)bar {
  NSString *q = [bar.text
      stringByTrimmingCharactersInSet:[NSCharacterSet
                                          whitespaceAndNewlineCharacterSet]];
  [bar resignFirstResponder];
  if (!q.length)
    return;
  self.path = [@"/search?q=" stringByAppendingString:[CVUtils urlEncode:q]];
  self.next = nil;
  [self load:NO];
}
- (NSInteger)numberOfSectionsInTableView:(UITableView *)table {
  return self.detail ? 3 : 1;
}
- (NSInteger)tableView:(UITableView *)table
    numberOfRowsInSection:(NSInteger)section {
  if (!self.item)
    return self.items.count;
  if (!self.detail)
    return 0;
  if (section == 0)
    return 1;
  if (section == 1)
    return MAX(1, [self.detail[@"episodes"] count]);
  return [self.detail[@"genres"] count] + 1;
}
- (NSString *)tableView:(UITableView *)t
    titleForHeaderInSection:(NSInteger)section {
  if (!self.detail)
    return nil;
  if (section == 1)
    return [self.detail[@"episodes"] count]
               ? VBText(@"Epizody", @"Episodes")
               : VBText(@"Přehrávání", @"Playback");
  if (section == 2)
    return VBText(@"Další", @"More");
  return nil;
}
- (CGFloat)tableView:(UITableView *)t heightForRowAtIndexPath:(NSIndexPath *)p {
  if (self.detail) {
    if (p.section)
      return 50;
    NSString *text = self.detail[@"description"] ?: @"";
    CGSize size = [text
             sizeWithFont:[UIFont systemFontOfSize:15]
        constrainedToSize:CGSizeMake(MAX(150, self.view.bounds.size.width - 32),
                                     600)
            lineBreakMode:UILineBreakModeWordWrap];
    return 180 + size.height;
  }
  return UI_USER_INTERFACE_IDIOM() == UIUserInterfaceIdiomPad ? 116 : 104;
}
- (UITableViewCell *)tableView:(UITableView *)table
         cellForRowAtIndexPath:(NSIndexPath *)p {
  UITableViewCell *cell =
      [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle
                             reuseIdentifier:nil];
  cell.frame=CGRectMake(0,0,self.view.bounds.size.width,[self tableView:table heightForRowAtIndexPath:p]);
  [cell layoutIfNeeded];
  cell.backgroundColor = [UIColor clearColor];
  cell.textLabel.textColor = [UIColor colorWithWhite:.15 alpha:1];
  cell.detailTextLabel.textColor = [UIColor colorWithWhite:.4 alpha:1];
  cell.textLabel.font = [UIFont boldSystemFontOfSize:16];
  cell.textLabel.numberOfLines = 2;
  cell.selectionStyle = UITableViewCellSelectionStyleGray;
  if (self.detail) {
    if (p.section == 0) {
      cell.selectionStyle = UITableViewCellSelectionStyleNone;
      CVImageView *poster =
          [[CVImageView alloc] initWithFrame:CGRectMake(16, 12, 92, 138)];
      poster.maxPixels = 300;
      poster.contentMode = UIViewContentModeScaleAspectFill;
      poster.clipsToBounds = YES;
      poster.layer.cornerRadius = 4;
      [poster setImageURL:self.item[@"poster"] placeholder:nil];
      [cell.contentView addSubview:poster];
      UILabel *title = [[UILabel alloc]
          initWithFrame:CGRectMake(122, 14, self.view.bounds.size.width - 138,
                                   78)];
      title.autoresizingMask = UIViewAutoresizingFlexibleWidth;
      title.backgroundColor = [UIColor clearColor];
      title.font = [UIFont boldSystemFontOfSize:21];
      title.numberOfLines = 3;
      title.text = self.detail[@"title"];
      [cell.contentView addSubview:title];
      UILabel *meta = [[UILabel alloc]
          initWithFrame:CGRectMake(122, 94, self.view.bounds.size.width - 138,
                                   55)];
      meta.autoresizingMask = UIViewAutoresizingFlexibleWidth;
      meta.backgroundColor = [UIColor clearColor];
      meta.numberOfLines = 3;
      meta.font = [UIFont systemFontOfSize:14];
      meta.text =
          [NSString stringWithFormat:@"%@   %@\n%@", self.item[@"year"] ?: @"",
                                     self.item[@"rating"] ?: @"",
                                     [self.item[@"type"] isEqual:@"series"]
                                         ? VBText(@"Seriál", @"TV series")
                                         : VBText(@"Film", @"Movie")];
      [cell.contentView addSubview:meta];
      UILabel *desc = [[UILabel alloc]
          initWithFrame:CGRectMake(16, 166, self.view.bounds.size.width - 32,
                                   [self tableView:table
                                       heightForRowAtIndexPath:p] -
                                       180)];
      desc.backgroundColor = [UIColor clearColor];
      desc.font = [UIFont systemFontOfSize:15];
      desc.numberOfLines = 0;
      desc.lineBreakMode = UILineBreakModeWordWrap;
      desc.text = self.detail[@"description"];
      desc.autoresizingMask = UIViewAutoresizingFlexibleWidth;
      [cell.contentView addSubview:desc];
    } else if (p.section == 1) {
      NSArray *eps = self.detail[@"episodes"];
      if (eps.count) {
        NSDictionary *ep = eps[p.row];
        cell.textLabel.text =
            [NSString stringWithFormat:@"S%@ · E%@ — %@", ep[@"season"],
                                       ep[@"episode"], ep[@"title"]];
      } else
        cell.textLabel.text = VBText(@"Přehrát film", @"Play movie");
      cell.textLabel.textColor = VBRed();
      cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    } else {
      NSArray *genres = self.detail[@"genres"];
      cell.textLabel.text = p.row < genres.count
                                ? CVDict(genres[p.row])[@"title"]
                                : VBText(@"Otevřít na webu", @"Open website");
      cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    }
  } else {
    NSDictionary *item = self.items[p.row];
    CGFloat h = [self tableView:table heightForRowAtIndexPath:p];
    CVImageView *poster = [[CVImageView alloc]
        initWithFrame:CGRectMake(12, 7, (h - 14) * 2 / 3, h - 14)];
    poster.maxPixels = 200;
    poster.contentMode = UIViewContentModeScaleAspectFill;
    poster.clipsToBounds = YES;
    poster.layer.cornerRadius = 3;
    poster.backgroundColor = [UIColor colorWithWhite:.25 alpha:1];
    [poster setImageURL:item[@"poster"] placeholder:nil];
    [cell.contentView addSubview:poster];
    CGFloat x = CGRectGetMaxX(poster.frame) + 14;
    UILabel *title = [[UILabel alloc]
        initWithFrame:CGRectMake(x, 12, self.view.bounds.size.width - x - 32,
                                 48)];
    title.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    title.backgroundColor = [UIColor clearColor];
    title.font = [UIFont boldSystemFontOfSize:17];
    title.numberOfLines = 2;
    title.text = item[@"title"];
    title.shadowColor = [UIColor whiteColor];
    title.shadowOffset = CGSizeMake(0, 1);
    [cell.contentView addSubview:title];
    UILabel *meta = [[UILabel alloc]
        initWithFrame:CGRectMake(x, 62, self.view.bounds.size.width - x - 30,
                                 32)];
    meta.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    meta.backgroundColor = [UIColor clearColor];
    meta.font = [UIFont systemFontOfSize:13];
    meta.textColor = [UIColor darkGrayColor];
    meta.text =
        [NSString stringWithFormat:@"%@   %@   %@", item[@"year"] ?: @"",
                                   item[@"rating"] ?: @"",
                                   [item[@"type"] isEqual:@"series"]
                                       ? VBText(@"Seriál", @"TV series")
                                       : VBText(@"Film", @"Movie")];
    [cell.contentView addSubview:meta];
    cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
  }
  return cell;
}
- (void)tableView:(UITableView *)table
    didSelectRowAtIndexPath:(NSIndexPath *)p {
  [table deselectRowAtIndexPath:p animated:YES];
  if (!self.detail) {
    if (p.row >= self.items.count)
      return;
    VBList *detail = [VBList new];
    detail.item = self.items[p.row];
    [self.navigationController pushViewController:detail animated:YES];
    return;
  }
  if (p.section == 1) {
    NSArray *eps = self.detail[@"episodes"];
    if (eps.count) {
      NSDictionary *ep = eps[p.row];
      NSMutableDictionary *playing = [self.item mutableCopy];
      playing[@"playKey"] = ep[@"url"];
      self.playing = playing;
      self.status.text = VBText(@"Načítání epizody…", @"Loading episode…");
      __weak VBList *weak = self;
      [self.task cancel];
      self.task = [VBAPI episode:ep
                      completion:^(NSArray *providers, NSError *error) {
                        if (error)
                          VBAlert(error.localizedDescription);
                        else
                          [weak startProviders:providers];
                      }];
    } else {
      self.playing = self.item;
      [self startProviders:self.detail[@"providers"]];
    }
  } else if (p.section == 2) {
    NSArray *genres = self.detail[@"genres"];
    if (p.row < genres.count) {
      VBList *list = [VBList new];
      list.title = CVDict(genres[p.row])[@"title"];
      list.path = CVDict(genres[p.row])[@"url"];
      [self.navigationController pushViewController:list animated:YES];
    } else
      [[UIApplication sharedApplication]
          openURL:[NSURL URLWithString:self.item[@"url"]]];
  }
}
- (void)startProviders:(NSArray *)providers {
  NSMutableArray *native = [NSMutableArray array];
  for (NSDictionary *p in providers)
    if ([[[NSURL URLWithString:p[@"url"]] host]
            isEqualToString:@"play.xpass.top"])
      [native addObject:p];
  if (!native.count) {
    VBAlert(VBText(@"Pro tento titul zatím není dostupný podporovaný zdroj.",
                   @"No supported source is available for this title yet."));
    return;
  }
  NSString *embed = CVDict(native[0])[@"url"];
  self.status.text = VBText(@"Připravuji video…", @"Preparing video…");
  __weak VBList *weak = self;
  [self.task cancel];
  self.task =
      [VBAPI resolve:embed
          completion:^(NSArray *sources, NSError *error) {
            VBList *s = weak;
            if (!s)
              return;
            s.status.text = @"";
            if (error) {
              VBAlert(error.localizedDescription);
              VBDiagnostic(@{@"resolveError" : error.localizedDescription});
              return;
            }
            VBDiagnostic(@{@"resolvedSources" : @(sources.count)});
            s.sources = sources;
            if (s.testMode || sources.count == 1)
              [s playSource:sources[0]];
            else {
              VBChoice *picker = [VBChoice new];
              picker.entries = sources;
              picker.title = VBText(@"Zdroj videa", @"Video source");
              picker.choose = ^(NSDictionary *source) {
                [weak playSource:source];
              };
              [s.navigationController pushViewController:picker animated:YES];
            }
          }];
}
- (void)playSource:(NSDictionary *)source {
  if ([source[@"playlist"] boolValue]) {
    __weak VBList *weak = self;
    self.task = [VBAPI playlist:source completion:^(NSArray *files, NSError *error) {
          VBList *s = weak;
          if (!s)
            return;
          if (error || !files.count) {
            VBAlert(
                error.localizedDescription
                    ?: VBText(
                           @"Tento zdroj není dostupný. Vyberte jiný.",
                           @"This source is unavailable. Choose another one."));
            return;
          }
          VBDiagnostic(@{@"playableFiles" : @(files.count)});
          if (files.count == 1 || s.testMode)
            [s playSource:files[0]];
          else {
            VBChoice *picker = [VBChoice new];
            picker.entries = files;
            picker.title = VBText(@"Kvalita", @"Quality");
            picker.choose = ^(NSDictionary *file) {
              [weak playSource:file];
            };
            [s.navigationController pushViewController:picker animated:YES];
          }
        }];
    return;
  }
  [[CVMediaProxy shared] ensureRunning];
  [CVMediaProxy shared].upstreamHeaders =
      @{@"Referer" : source[@"referer"] ?: @"https://vidbox.cx/"};
  __weak VBList *weak = self;
  void (^play)(NSString *, BOOL) = ^(NSString *url, BOOL selectableCaptions) {
    VBList *s = weak;
    if (!s || !url.length)
      return;
    if (!s.testMode)
      [VBAPI remember:s.playing ?: s.item];
    if (selectableCaptions && !CVArr(source[@"tracks"]).count) {
      NSDictionary *item = s.testMode ? nil : (s.playing ?: s.item);
      VBHLSPlayer *player = [VBHLSPlayer new];
      player.player = [AVPlayer playerWithURL:[NSURL URLWithString:url]];
      player.resumeKey = item[@"playKey"] ?: item[@"url"];
      player.modalPresentationStyle = UIModalPresentationFullScreen;
      s.hlsPlayer = player;
      [s presentViewController:player animated:YES completion:nil];
      return;
    }
    VBPlayer *player =
        [[VBPlayer alloc] initWithContentURL:[NSURL URLWithString:url]];
    player.item = s.testMode ? nil : (s.playing ?: s.item);
    player.subtitleTracks = CVArr(source[@"tracks"]);
    player.subtitleReferer = CVStr(source[@"referer"]);
    VBDiagnostic(@{@"subtitleTracks": @(player.subtitleTracks.count)});
    s.player = player;
    [s presentMoviePlayerViewControllerAnimated:player];
  };
  if ([[[NSURL URLWithString:source[@"url"]] pathExtension].lowercaseString
          isEqualToString:@"mp4"]) {
    play([[CVMediaProxy shared]
        proxyURLForURL:[NSURL URLWithString:source[@"url"]]], NO);
    return;
  }
  // Inspect the HLS master with our TLS client and expose only renditions the
  // old hardware can decode.
  self.task = [CVHTTP
             get:source[@"url"]
         headers:@{
           @"User-Agent" : @"Mozilla/5.0",
           @"Referer" : source[@"referer"] ?: @"https://vidbox.cx/"
         }
      completion:^(NSInteger status, NSData *body, NSDictionary *headers,
                   NSError *error) {
        if (error || status >= 400) {
          VBAlert(
              error.localizedDescription
                  ?: VBText(@"Video není dostupné.", @"Video unavailable."));
          return;
        }
        NSString *text = [[NSString alloc] initWithData:body
                                               encoding:NSUTF8StringEncoding];
        NSString *url = nil;
        BOOL selectableCaptions = NO;
        if ([text hasPrefix:@"#EXTM3U"] &&
            [text rangeOfString:@"#EXT-X-STREAM-INF"].location != NSNotFound) {
          NSArray *audio = nil;
          NSDictionary *captions = nil;
          NSArray *variants = [CVPlayback
              variantsFromMaster:text
                         baseURL:[NSURL URLWithString:CVStr(headers[@"cv-final-url"]) ?: source[@"url"]]
                 audioRenditions:&audio
               captionRenditions:&captions];
          NSMutableArray *valid = [NSMutableArray array];
          for (CVVariant *v in variants) {
            NSString *codecs = v.codecs ?: @"";
            if ([CVPlayback deviceCanPlay:v] &&
                ([codecs rangeOfString:@"hvc" options:NSCaseInsensitiveSearch]
                     .location == NSNotFound) &&
                ([codecs rangeOfString:@"hev" options:NSCaseInsensitiveSearch]
                     .location == NSNotFound)) {
              v.url = [[CVMediaProxy shared]
                  proxyURLForURL:[NSURL URLWithString:v.url]];
              if (v.url.length) [valid addObject:v];
            }
          }
          if (!valid.count) {
            VBAlert(VBText(
                @"Tento zdroj nemá kvalitu podporovanou zařízením.",
                @"This source has no quality supported by this device."));
            return;
          }
          NSString *audioURL = nil;
          NSURL *a = CVFirst(audio);
          if (a)
            audioURL = [[CVMediaProxy shared] proxyURLForURL:a];
          NSString *master = [CVPlayback masterPlaylistForVariants:valid startingWith:nil
              audioPlaylistURL:audioURL captionRenditions:captions];
          selectableCaptions = [master rangeOfString:@",SUBTITLES="].location != NSNotFound;
          VBDiagnostic(@{@"nativeSubtitleMaster": @(selectableCaptions)});
          url = [[CVMediaProxy shared] proxyURLForPlaylistText:master];
        } else
          url = [[CVMediaProxy shared]
              proxyURLForURL:[NSURL URLWithString:source[@"url"]]];
        play(url, selectableCaptions);
      }];
}
- (void)dealloc {
  [self.task cancel];
}
@end

@interface VBSettingsView : UITableViewController <UIActionSheetDelegate>
@end
@implementation VBSettingsView
- (id)init {
  return [super initWithStyle:UITableViewStyleGrouped];
}
- (void)viewDidLoad {
  [super viewDidLoad];
  self.title = VBText(@"Nastavení", @"Settings");
}
- (NSInteger)numberOfSectionsInTableView:(UITableView *)t {
  return 3;
}
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s {
  return s == 0 ? 3 : (s == 1 ? 2 : 1);
}
- (NSString *)tableView:(UITableView *)t titleForHeaderInSection:(NSInteger)s {
  return s == 0 ? VBText(@"Jazyk aplikace", @"App language")
                : (s == 1 ? VBText(@"Úložiště", @"Storage") :
                    [NSString stringWithFormat:@"Vidbox %@", [[NSBundle mainBundle] objectForInfoDictionaryKey:@"CFBundleShortVersionString"]]);
}
- (NSString *)tableView:(UITableView *)t titleForFooterInSection:(NSInteger)s {
  return s == 2
             ? VBText(
                   @"Neoficiální klient Vidbox. Dostupnost videí závisí na "
                   @"poskytovateli. Oblíbené a historie zůstávají v zařízení.",
                   @"Unofficial Vidbox client. Video availability depends on "
                   @"the provider. Watchlist and history are stored on this "
                   @"device.")
             : nil;
}
- (UITableViewCell *)tableView:(UITableView *)t
         cellForRowAtIndexPath:(NSIndexPath *)p {
  UITableViewCell *c =
      [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault
                             reuseIdentifier:nil];
  if (p.section == 0) {
    c.textLabel.text = @[
      VBText(@"Podle systému", @"System language"), @"Čeština", @"English"
    ][p.row];
    NSString *lang =
        [[NSUserDefaults standardUserDefaults] stringForKey:@"VBLanguage"]
            ?: @"";
    if ([lang isEqual:@[ @"", @"cs", @"en" ][p.row]])
      c.accessoryType = UITableViewCellAccessoryCheckmark;
  } else if (p.section == 1)
    c.textLabel.text =
        p.row ? VBText(@"Smazat historii přehrávání", @"Clear playback history")
              : VBText(@"Vyprázdnit mezipaměť obrázků", @"Clear image cache");
  else {
    c.textLabel.text = @"vidbox.cx";
    c.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
  }
  return c;
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)p {
  [t deselectRowAtIndexPath:p animated:YES];
  if (p.section == 0) {
    [[NSUserDefaults standardUserDefaults]
        setObject:@[ @"", @"cs", @"en" ][p.row]
           forKey:@"VBLanguage"];
    [t reloadData];
    VBAlert(VBText(@"Jazyk se plně projeví po novém otevření aplikace.",
                   @"The language will fully update when you reopen the app."));
  } else if (p.section == 1 && !p.row)
    [[CVImageLoader shared] clearDiskWithCompletion:^{
      [[CVImageLoader shared] clearMemory];
      VBAlert(VBText(@"Mezipaměť vymazána.", @"Cache cleared."));
    }];
  else if (p.section == 1) {
    UIActionSheet *s = [[UIActionSheet alloc]
                 initWithTitle:VBText(@"Smazat historii?", @"Clear history?")
                      delegate:self
             cancelButtonTitle:VBText(@"Zrušit", @"Cancel")
        destructiveButtonTitle:VBText(@"Smazat historii", @"Clear history")
             otherButtonTitles:nil];
    [s showInView:self.view];
  } else
    [[UIApplication sharedApplication]
        openURL:[NSURL URLWithString:@"https://vidbox.cx/"]];
}
- (void)actionSheet:(UIActionSheet *)s clickedButtonAtIndex:(NSInteger)i {
  if (i == s.destructiveButtonIndex)
    [[NSUserDefaults standardUserDefaults] removeObjectForKey:@"VBHistory"];
}
@end

@interface VBApp ()
@property(nonatomic, strong) UITabBarController *tabs;
@end
@implementation VBApp
- (BOOL)application:(UIApplication *)application
    didFinishLaunchingWithOptions:(NSDictionary *)options {
  [CVSettings registerDefaults];
  [CVTLSSocket warmUp];
  [[CVImageLoader shared] pruneDisk];
  application.statusBarStyle = UIStatusBarStyleBlackOpaque;
  UINavigationBar *appearance = [UINavigationBar appearance];
  appearance.tintColor = VBRed();
  [appearance setBackgroundImage:VBGradient(CGSizeMake(2, 44),
                                            [UIColor colorWithRed:.81
                                                            green:.28
                                                             blue:.27
                                                            alpha:1],
                                            VBRed())
                   forBarMetrics:UIBarMetricsDefault];
  [appearance setTitleTextAttributes:@{
    UITextAttributeTextColor : [UIColor colorWithWhite:.98 alpha:1],
    UITextAttributeTextShadowColor : [UIColor colorWithWhite:0 alpha:.6],
    UITextAttributeTextShadowOffset :
        [NSValue valueWithUIOffset:UIOffsetMake(0, -1)]
  }];
  NSMutableArray *controllers = [NSMutableArray array];
  NSArray *names = @[
    VBText(@"Filmy", @"Movies"), VBText(@"Seriály", @"TV series"),
    VBText(@"Hledat", @"Search"), VBText(@"Knihovna", @"Library"),
    VBText(@"Nastavení", @"Settings")
  ];
  for (NSUInteger i = 0; i < 5; i++) {
    UIViewController *v;
    if (i == 4)
      v = [VBSettingsView new];
    else {
      VBList *list = [VBList new];
      if (i < 2)
        list.path = i ? @"/series" : @"/all-movies";
      if (i == 2)
        list.search = YES;
      if (i == 3)
        list.libraryKey = @"VBWatchlist";
      v = list;
    }
    v.title = names[i];
    UINavigationController *nav =
        [[UINavigationController alloc] initWithRootViewController:v];
    nav.tabBarItem = [[UITabBarItem alloc]
        initWithTitle:names[i]
                image:[UIImage imageNamed:@[
                  @"tab-movies", @"tab-series", @"tab-search", @"tab-library",
                  @"tab-settings"
                ][i]]
                  tag:i];
    [controllers addObject:nav];
  }
  self.tabs = [UITabBarController new];
  self.tabs.viewControllers = controllers;
  self.tabs.tabBar.tintColor = VBRed();
  self.window = [[UIWindow alloc] initWithFrame:[[UIScreen mainScreen] bounds]];
  self.window.rootViewController = self.tabs;
  [self.window makeKeyAndVisible];
  return YES;
}
- (BOOL)application:(UIApplication *)application
              openURL:(NSURL *)url
    sourceApplication:(NSString *)source
           annotation:(id)annotation {
  if (![url.scheme isEqualToString:@"vidbox"])
    return NO;
  if (![[NSFileManager defaultManager]
          fileExistsAtPath:@"/tmp/vidbox-enable-testing"])
    return NO;
  if ([url.host isEqualToString:@"snapshot"]) {
    CGImageRef (*grab)(void) = dlsym(RTLD_DEFAULT, "UIGetScreenImage");
    CGImageRef screen = grab ? grab() : NULL;
    UIImage *image;
    if (screen) {
      image = [UIImage imageWithCGImage:screen];
      CGImageRelease(screen);
    } else {
      UIGraphicsBeginImageContextWithOptions(self.window.bounds.size, NO, 0);
      [self.window.layer renderInContext:UIGraphicsGetCurrentContext()];
      image = UIGraphicsGetImageFromCurrentImageContext();
      UIGraphicsEndImageContext();
    }
    [UIImagePNGRepresentation(image) writeToFile:@"/tmp/vidbox-screen.png" atomically:YES];
    return YES;
  }
  if ([url.host isEqualToString:@"test-subtitles"]) {
    NSString *address = [CVUtils parseQuery:url.query][@"url"];
    if (!address.length)
      return NO;
    self.tabs.selectedIndex = 0;
    UINavigationController *nav = self.tabs.viewControllers[0];
    [nav popToRootViewControllerAnimated:NO];
    VBList *list = CVFirst(nav.viewControllers);
    list.testMode = YES;
    [list playSource:@{@"url": address, @"referer": address, @"playlist": @YES}];
    return YES;
  }
  if ([url.host isEqualToString:@"test-subtitle-menu"] || [url.host isEqualToString:@"test-subtitle-select"]) {
    UINavigationController *nav = self.tabs.viewControllers[0];
    VBList *list = CVFirst(nav.viewControllers);
    id player = list.hlsPlayer ?: (id)list.player;
    if ([url.host isEqualToString:@"test-subtitle-menu"]) {
      [player showSubtitleChoices];
    } else {
      NSInteger index = [[CVUtils parseQuery:url.query][@"index"] integerValue];
      UIActionSheet *sheet = [player subtitleSheet];
      if (sheet.visible && index >= 0 && index < sheet.numberOfButtons) {
        [player actionSheet:sheet clickedButtonAtIndex:index];
        sheet.delegate = nil;
        [sheet dismissWithClickedButtonIndex:index animated:NO];
      }
    }
    return player != nil;
  }
  if ([url.host isEqualToString:@"test-ios5"]) {
    NSMutableDictionary *checks=[CVFoundationCompatibilityTest() mutableCopy];
    VBList *legacy=[VBList new];legacy.path=@"/all-movies";legacy.forceLegacyRefresh=YES;legacy.title=@"Vidbox";
    UINavigationController *nav=self.tabs.viewControllers[0];self.tabs.selectedIndex=0;
    [nav popToRootViewControllerAnimated:NO];[nav pushViewController:legacy animated:NO];(void)legacy.view;
    checks[@"legacyRefreshButton"]=@(legacy.navigationItem.leftBarButtonItem.action==@selector(refresh));
    checks[@"noUIKitRefreshControl"]=@(legacy.pullRefresh==nil);
    VBDiagnostic(checks);return YES;
  }
  if ([url.host isEqualToString:@"test-catalog"]) {
    VBDiagnostic(@{@"caBundle":@([CVTLSSocket caBundleAvailable])});
    [VBAPI catalog:@"/search?q=Pulp%20Fiction" completion:^(NSArray *items,NSString *next,NSError *error) {
      VBDiagnostic(@{@"searchCount":@(items.count),@"searchPassed":@(!error && items.count>0)});
      if(!items.count) return;
      NSDictionary *item=items[0];
      NSArray *saved=[VBAPI library:@"VBTestLibrary"];
      [VBAPI toggle:item key:@"VBTestLibrary"]; BOOL added=[VBAPI contains:item key:@"VBTestLibrary"];
      [VBAPI toggle:item key:@"VBTestLibrary"]; BOOL removed=![VBAPI contains:item key:@"VBTestLibrary"];
      [[NSUserDefaults standardUserDefaults] setObject:saved forKey:@"VBTestLibrary"];
      VBDiagnostic(@{@"libraryPassed":@(added && removed)});
      [VBAPI detail:item completion:^(NSDictionary *d,NSError *e) {
        VBDiagnostic(@{@"movieDetailPassed":@(!e && [d[@"providers"] count]>0 && [d[@"description"] length]>0)});
      }];
    }];
    [VBAPI catalog:@"/series" completion:^(NSArray *items,NSString *next,NSError *error) {
      VBDiagnostic(@{@"seriesCount":@(items.count),@"seriesPassed":@(!error && items.count>0)});
      if(!items.count) return;
      [VBAPI detail:items[0] completion:^(NSDictionary *d,NSError *e) {
        NSArray *episodes=d[@"episodes"];
        VBDiagnostic(@{@"seriesDetailPassed":@(!e && episodes.count>0),@"episodeCount":@(episodes.count)});
        if(!episodes.count) return;
        [VBAPI episode:episodes[0] completion:^(NSArray *providers,NSError *failure) {
          VBDiagnostic(@{@"episodeSourcesPassed":@(!failure && providers.count>0),@"episodeProviderCount":@(providers.count)});
        }];
      }];
    }];
    return YES;
  }
  if ([url.host isEqualToString:@"test-play"]) {
    self.tabs.selectedIndex = 0;
    UINavigationController *nav = self.tabs.viewControllers[0];
    VBList *detail = [VBList new];
    detail.item = @{
      @"title" : @"Pulp Fiction",
      @"url" : @"https://vidbox.cx/film/2d48z9-pulp-fiction-1994",
      @"poster" : @"",
      @"type" : @"movie",
      @"year" : @"1994"
    };
    [nav popToRootViewControllerAnimated:NO];
    [nav pushViewController:detail animated:NO];
    (void)detail.view;
    detail.playing = detail.item;
    detail.testMode = YES;
    [detail startProviders:@[
      @{@"name" : @"Quasar", @"url" : @"https://play.xpass.top/e/movie/680"}
    ]];
    return YES;
  }
  return NO;
}
@end
