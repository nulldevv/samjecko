#import "IMMainViewController.h"
#import "IMVUMeterView.h"
#import "IMCommon.h"
#import "IMIcons.h"
#import <QuartzCore/QuartzCore.h>

@interface IMMainViewController () {
    IMAudioEngine *_engine;
    IMAudioStreamer *_streamer;

    IMVUMeterView *_vuMeter;
    UIButton *_streamButton;
    UIButton *_muteButton;
    UILabel *_statusLabel;
    UILabel *_targetLabel;
    UILabel *_httpUrlLabel;
    UILabel *_statsLabel;
    UIView *_statusIndicator;
}
@end

@implementation IMMainViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"MicRemote";
    self.view.backgroundColor = [UIColor colorWithRed:0.12 green:0.12 blue:0.14 alpha:1.0];

    UIButton *setBtnView = [UIButton buttonWithType:UIButtonTypeCustom];
    setBtnView.frame = CGRectMake(0, 0, 32, 30);
    [setBtnView setImage:[IMIcons settingsIcon:CGSizeMake(20, 20) color:[UIColor whiteColor]] forState:UIControlStateNormal];
    [setBtnView addTarget:self action:@selector(settingsTapped) forControlEvents:UIControlEventTouchUpInside];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithCustomView:setBtnView];

    [self setupUI];
    [self setupAudioAndStreamer];
    [self updateLabels];
}

- (void)setupUI {
    CGFloat w = self.view.bounds.size.width;
    CGFloat h = self.view.bounds.size.height;

    // Status Card View
    UIView *card = [[UIView alloc] initWithFrame:CGRectMake(16, 12, w - 32, 114)];
    card.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    card.backgroundColor = [UIColor colorWithRed:0.18 green:0.18 blue:0.20 alpha:1.0];
    card.layer.cornerRadius = 8.0;
    card.layer.borderColor = [UIColor colorWithWhite:0.3 alpha:0.8].CGColor;
    card.layer.borderWidth = 1.0;
    card.layer.shadowColor = [UIColor blackColor].CGColor;
    card.layer.shadowOffset = CGSizeMake(0, 2);
    card.layer.shadowOpacity = 0.4;
    card.layer.shadowRadius = 4.0;
    [self.view addSubview:card];

    // Status Indicator Light
    _statusIndicator = [[UIView alloc] initWithFrame:CGRectMake(16, 14, 14, 14)];
    _statusIndicator.layer.cornerRadius = 7.0;
    _statusIndicator.backgroundColor = [UIColor grayColor];
    _statusIndicator.layer.borderColor = [UIColor colorWithWhite:0.2 alpha:1.0].CGColor;
    _statusIndicator.layer.borderWidth = 1.0;
    [card addSubview:_statusIndicator];

    _statusLabel = [[UILabel alloc] initWithFrame:CGRectMake(38, 11, card.bounds.size.width - 48, 20)];
    _statusLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    _statusLabel.backgroundColor = [UIColor clearColor];
    _statusLabel.textColor = [UIColor whiteColor];
    _statusLabel.font = [UIFont boldSystemFontOfSize:15.0];
    _statusLabel.text = IMLocalizedString(@"STREAM_IDLE");
    [card addSubview:_statusLabel];

    _targetLabel = [[UILabel alloc] initWithFrame:CGRectMake(16, 36, card.bounds.size.width - 32, 18)];
    _targetLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    _targetLabel.backgroundColor = [UIColor clearColor];
    _targetLabel.textColor = [UIColor colorWithWhite:0.75 alpha:1.0];
    _targetLabel.font = [UIFont systemFontOfSize:12.0];
    [card addSubview:_targetLabel];

    _httpUrlLabel = [[UILabel alloc] initWithFrame:CGRectMake(16, 58, card.bounds.size.width - 32, 18)];
    _httpUrlLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    _httpUrlLabel.backgroundColor = [UIColor clearColor];
    _httpUrlLabel.textColor = [UIColor colorWithRed:0.45 green:0.9 blue:0.55 alpha:1.0];
    _httpUrlLabel.font = [UIFont systemFontOfSize:12.0];
    [card addSubview:_httpUrlLabel];

    _statsLabel = [[UILabel alloc] initWithFrame:CGRectMake(16, 82, card.bounds.size.width - 32, 20)];
    _statsLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    _statsLabel.backgroundColor = [UIColor clearColor];
    _statsLabel.textColor = [UIColor colorWithRed:0.4 green:0.75 blue:1.0 alpha:1.0];
    _statsLabel.font = [UIFont fontWithName:@"Courier" size:12.0] ?: [UIFont systemFontOfSize:12.0];
    _statsLabel.text = @"Packets: 0 | 0 KB (Live RAM Stream)";
    [card addSubview:_statsLabel];

    // VU Meter View
    _vuMeter = [[IMVUMeterView alloc] initWithFrame:CGRectMake(16, 138, w - 32, 55)];
    _vuMeter.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    [self.view addSubview:_vuMeter];

    // Stream On/Off Button with Vector Broadcast Icon
    CGFloat btnW = 190.0;
    CGFloat btnH = 58.0;
    CGFloat btnY = 212.0;
    if (h > 480) btnY += 20;

    _streamButton = [UIButton buttonWithType:UIButtonTypeCustom];
    _streamButton.frame = CGRectMake((w - btnW) / 2.0, btnY, btnW, btnH);
    _streamButton.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin;
    [_streamButton setImage:[IMIcons broadcastIcon:CGSizeMake(22, 22) color:[UIColor whiteColor]] forState:UIControlStateNormal];
    [_streamButton setTitle:[NSString stringWithFormat:@"  %@", IMLocalizedString(@"START_STREAM")] forState:UIControlStateNormal];
    _streamButton.titleLabel.font = [UIFont boldSystemFontOfSize:15.0];
    _streamButton.layer.cornerRadius = 10.0;
    _streamButton.layer.masksToBounds = YES;
    _streamButton.layer.borderWidth = 2.0;
    _streamButton.layer.borderColor = [UIColor colorWithRed:0.2 green:0.7 blue:0.3 alpha:1.0].CGColor;
    _streamButton.backgroundColor = [UIColor colorWithRed:0.1 green:0.55 blue:0.2 alpha:1.0];
    [_streamButton addTarget:self action:@selector(streamButtonTapped) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:_streamButton];

    // Mute Button with Vector Microphone Icon
    CGFloat muteW = 140.0;
    CGFloat muteH = 42.0;
    _muteButton = [UIButton buttonWithType:UIButtonTypeCustom];
    _muteButton.frame = CGRectMake((w - muteW) / 2.0, btnY + btnH + 16, muteW, muteH);
    _muteButton.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin;
    [_muteButton setImage:[IMIcons micIcon:CGSizeMake(18, 18) muted:NO color:[UIColor whiteColor]] forState:UIControlStateNormal];
    [_muteButton setTitle:[NSString stringWithFormat:@"  %@", IMLocalizedString(@"MUTE")] forState:UIControlStateNormal];
    _muteButton.titleLabel.font = [UIFont boldSystemFontOfSize:14.0];
    _muteButton.layer.cornerRadius = 6.0;
    _muteButton.layer.borderWidth = 1.0;
    _muteButton.layer.borderColor = [UIColor colorWithWhite:0.4 alpha:1.0].CGColor;
    _muteButton.backgroundColor = [UIColor colorWithRed:0.22 green:0.22 blue:0.24 alpha:1.0];
    [_muteButton addTarget:self action:@selector(muteButtonTapped) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:_muteButton];
}

- (void)setupAudioAndStreamer {
    NSUserDefaults *defs = [NSUserDefaults standardUserDefaults];
    NSInteger rate = [defs integerForKey:IM_KEY_SAMPLE_RATE];
    if (rate == 0) rate = IM_DEFAULT_SAMPLE_RATE;

    _engine = [[IMAudioEngine alloc] initWithSampleRate:(Float64)rate bufferByteSize:1024];
    _engine.delegate = self;

    _streamer = [[IMAudioStreamer alloc] init];
    _streamer.delegate = self;
}

- (void)updateLabels {
    NSUserDefaults *defs = [NSUserDefaults standardUserDefaults];
    NSString *host = [defs stringForKey:IM_KEY_HOST] ?: IM_DEFAULT_HOST;
    NSInteger port = [defs integerForKey:IM_KEY_PORT];
    if (port == 0) port = IM_DEFAULT_PORT;
    NSString *proto = [defs stringForKey:IM_KEY_PROTOCOL] ?: IM_DEFAULT_PROTOCOL;
    NSInteger rate = [defs integerForKey:IM_KEY_SAMPLE_RATE];
    if (rate == 0) rate = IM_DEFAULT_SAMPLE_RATE;

    _targetLabel.text = [NSString stringWithFormat:@"PC: %@:%ld (%@, %ld Hz)", host, (long)port, proto, (long)rate];
    _httpUrlLabel.text = [NSString stringWithFormat:@"Live WAV: http://%@:%d/stream.wav", [IMAudioStreamer localWiFiIPAddress], IM_HTTP_STREAM_PORT];
}

- (void)streamButtonTapped {
    if (_streamer.isStreaming) {
        [_engine stopRecording];
        [_streamer stopStreaming];
        [_vuMeter reset];

        _statusIndicator.backgroundColor = [UIColor grayColor];
        _statusLabel.text = IMLocalizedString(@"STREAM_IDLE");
        [_streamButton setTitle:[NSString stringWithFormat:@"  %@", IMLocalizedString(@"START_STREAM")] forState:UIControlStateNormal];
        _streamButton.backgroundColor = [UIColor colorWithRed:0.1 green:0.55 blue:0.2 alpha:1.0];
        _streamButton.layer.borderColor = [UIColor colorWithRed:0.2 green:0.7 blue:0.3 alpha:1.0].CGColor;
    } else {
        NSUserDefaults *defs = [NSUserDefaults standardUserDefaults];
        NSString *host = [defs stringForKey:IM_KEY_HOST] ?: IM_DEFAULT_HOST;
        NSInteger port = [defs integerForKey:IM_KEY_PORT];
        if (port == 0) port = IM_DEFAULT_PORT;
        NSString *proto = [defs stringForKey:IM_KEY_PROTOCOL] ?: IM_DEFAULT_PROTOCOL;
        NSInteger rate = [defs integerForKey:IM_KEY_SAMPLE_RATE];
        if (rate == 0) rate = IM_DEFAULT_SAMPLE_RATE;

        _engine.sampleRate = (Float64)rate;

        NSString *streamErr = nil;
        if (![_streamer startStreamingToHost:host port:port protocol:proto sampleRate:rate error:&streamErr]) {
            UIAlertView *alert = [[UIAlertView alloc] initWithTitle:IMLocalizedString(@"STREAM_ERROR")
                                                            message:streamErr
                                                           delegate:nil
                                                  cancelButtonTitle:@"OK"
                                                  otherButtonTitles:nil];
            [alert show];
            return;
        }

        NSString *recErr = nil;
        if (![_engine startRecording:&recErr]) {
            [_streamer stopStreaming];
            UIAlertView *alert = [[UIAlertView alloc] initWithTitle:IMLocalizedString(@"STREAM_ERROR")
                                                            message:recErr
                                                           delegate:nil
                                                  cancelButtonTitle:@"OK"
                                                  otherButtonTitles:nil];
            [alert show];
            return;
        }

        _statusIndicator.backgroundColor = [UIColor colorWithRed:0.1 green:0.85 blue:0.2 alpha:1.0];
        _statusLabel.text = IMLocalizedString(@"STREAM_ACTIVE");
        [_streamButton setTitle:[NSString stringWithFormat:@"  %@", IMLocalizedString(@"STOP_STREAM")] forState:UIControlStateNormal];
        _streamButton.backgroundColor = [UIColor colorWithRed:0.7 green:0.15 blue:0.1 alpha:1.0];
        _streamButton.layer.borderColor = [UIColor colorWithRed:0.9 green:0.3 blue:0.2 alpha:1.0].CGColor;
    }
}

- (void)muteButtonTapped {
    _engine.isMuted = !_engine.isMuted;
    _vuMeter.isMuted = _engine.isMuted;
    if (_engine.isMuted) {
        [_muteButton setImage:[IMIcons micIcon:CGSizeMake(18, 18) muted:YES color:[UIColor whiteColor]] forState:UIControlStateNormal];
        [_muteButton setTitle:[NSString stringWithFormat:@"  %@", IMLocalizedString(@"UNMUTE")] forState:UIControlStateNormal];
        _muteButton.backgroundColor = [UIColor colorWithRed:0.5 green:0.15 blue:0.15 alpha:1.0];
        if (_streamer.isStreaming) {
            _statusLabel.text = IMLocalizedString(@"STATUS_MUTED");
            _statusIndicator.backgroundColor = [UIColor orangeColor];
        }
    } else {
        [_muteButton setImage:[IMIcons micIcon:CGSizeMake(18, 18) muted:NO color:[UIColor whiteColor]] forState:UIControlStateNormal];
        [_muteButton setTitle:[NSString stringWithFormat:@"  %@", IMLocalizedString(@"MUTE")] forState:UIControlStateNormal];
        _muteButton.backgroundColor = [UIColor colorWithRed:0.22 green:0.22 blue:0.24 alpha:1.0];
        if (_streamer.isStreaming) {
            _statusLabel.text = IMLocalizedString(@"STREAM_ACTIVE");
            _statusIndicator.backgroundColor = [UIColor colorWithRed:0.1 green:0.85 blue:0.2 alpha:1.0];
        }
    }
}

- (void)settingsTapped {
    if (_streamer.isStreaming) {
        [self streamButtonTapped];
    }
    IMSettingsViewController *settingsVC = [[IMSettingsViewController alloc] init];
    settingsVC.delegate = self;
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:settingsVC];
    nav.navigationBar.tintColor = [UIColor colorWithRed:0.68 green:0.14 blue:0.16 alpha:1.0];
    [self presentViewController:nav animated:YES completion:nil];
}

#pragma mark - IMAudioEngineDelegate

- (void)audioEngineDidProduceAudioBytes:(const void *)bytes length:(NSUInteger)length {
    [_streamer sendAudioData:bytes length:length];
}

- (void)audioEngineDidUpdateLevel:(float)level peakLevel:(float)peakLevel {
    _vuMeter.peakLevel = peakLevel;
    _vuMeter.level = level;
}

#pragma mark - IMAudioStreamerDelegate

- (void)audioStreamerDidUpdateStatsPackets:(NSUInteger)packets bytes:(NSUInteger)bytes {
    double kb = (double)bytes / 1024.0;
    _statsLabel.text = [NSString stringWithFormat:@"Packets: %lu | %.1f KB", (unsigned long)packets, kb];
}

#pragma mark - IMSettingsDelegate

- (void)settingsDidUpdate {
    [self updateLabels];
    NSUserDefaults *defs = [NSUserDefaults standardUserDefaults];
    NSInteger rate = [defs integerForKey:IM_KEY_SAMPLE_RATE];
    if (rate == 0) rate = IM_DEFAULT_SAMPLE_RATE;
    _engine.sampleRate = (Float64)rate;
}

@end
