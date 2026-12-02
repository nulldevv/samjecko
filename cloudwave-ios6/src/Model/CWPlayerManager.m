#import "CWPlayerManager.h"

NSString * const CWPlayerStateChangedNotification = @"CWPlayerStateChangedNotification";
NSString * const CWPlayerProgressNotification = @"CWPlayerProgressNotification";

@interface CWPlayerManager () {
    AVAudioPlayer *_audioPlayer;
    NSTimer *_progressTimer;
    NSInteger _playGeneration;
}
@property (nonatomic, strong) CWTrack *currentTrack;
@property (nonatomic, assign) BOOL isPlaying;
@property (nonatomic, assign) BOOL isBuffering;
@property (nonatomic, assign) NSTimeInterval currentTime;
@property (nonatomic, assign) NSTimeInterval duration;
@end

@implementation CWPlayerManager

+ (instancetype)sharedManager {
    static CWPlayerManager *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[CWPlayerManager alloc] init];
    });
    return instance;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _isPlaying = NO;
        _isBuffering = NO;
        _currentTime = 0;
        _duration = 0;
        _playGeneration = 0;
        
        // Setup Audio Session for Background Audio
        AVAudioSession *session = [AVAudioSession sharedInstance];
        NSError *err = nil;
        if ([session respondsToSelector:@selector(setCategory:error:)]) {
            [session setCategory:AVAudioSessionCategoryPlayback error:&err];
        }
        if ([session respondsToSelector:@selector(setActive:error:)]) {
            [session setActive:YES error:&err];
        }
    }
    return self;
}

- (void)playTrack:(CWTrack *)track {
    [self playTrack:track inQueue:self.queue];
}

- (void)playTrack:(CWTrack *)track inQueue:(NSArray *)queue {
    if (!track) return;
    if (queue.count > 0) {
        self.queue = queue;
    }
    _playGeneration++;
    NSInteger gen = _playGeneration;

    if (_audioPlayer) {
        [_audioPlayer stop];
        _audioPlayer.delegate = nil;
        _audioPlayer = nil;
    }
    [_progressTimer invalidate];
    _progressTimer = nil;

    self.currentTrack = track;
    self.duration = track.duration > 0 ? track.duration : 180.0;
    self.currentTime = 0;
    self.isPlaying = NO;
    self.isBuffering = YES;
    [self notifyStateChanged];

    __weak CWPlayerManager *weakSelf = self;
    [[CWMusicStore sharedStore] fetchPlayableAudioForTrack:track
                                              initialReady:^(NSString *localFilePath, BOOL isPartial, NSError *error) {
        CWPlayerManager *strongSelf = weakSelf;
        if (!strongSelf || strongSelf->_playGeneration != gen) return;
        strongSelf.isBuffering = NO;
        if (!localFilePath || error) {
            [strongSelf notifyStateChanged];
            return;
        }
        [strongSelf startAudioPlayerWithFile:localFilePath atTime:0.0 autoPlay:YES];
    } fullReady:^(NSString *localFilePath, NSError *error) {
        CWPlayerManager *strongSelf = weakSelf;
        if (!strongSelf || strongSelf->_playGeneration != gen || !localFilePath || error) return;
        NSTimeInterval curTime = strongSelf->_audioPlayer ? strongSelf->_audioPlayer.currentTime : strongSelf.currentTime;
        BOOL wasPlaying = strongSelf.isPlaying;
        [strongSelf startAudioPlayerWithFile:localFilePath atTime:curTime autoPlay:wasPlaying];
    }];
}

- (void)startAudioPlayerWithFile:(NSString *)filePath atTime:(NSTimeInterval)seekTime autoPlay:(BOOL)autoPlay {
    NSError *err = nil;
    NSURL *fileURL = [NSURL fileURLWithPath:filePath];
    AVAudioPlayer *newPlayer = [[AVAudioPlayer alloc] initWithContentsOfURL:fileURL error:&err];
    if (!newPlayer) {
        NSData *raw = [NSData dataWithContentsOfFile:filePath];
        if (raw.length > 0) {
            newPlayer = [[AVAudioPlayer alloc] initWithData:raw error:&err];
        }
    }
    if (!newPlayer) {
        self.isPlaying = NO;
        [self notifyStateChanged];
        return;
    }

    if (_audioPlayer) {
        _audioPlayer.delegate = nil;
        [_audioPlayer stop];
    }
    _audioPlayer = newPlayer;
    _audioPlayer.delegate = self;
    [_audioPlayer prepareToPlay];

    if (_audioPlayer.duration > 1.0) {
        self.duration = MAX(self.currentTrack.duration, _audioPlayer.duration);
    }
    if (seekTime > 0.1 && seekTime < _audioPlayer.duration) {
        _audioPlayer.currentTime = seekTime;
        self.currentTime = seekTime;
    }

    if (autoPlay) {
        [_audioPlayer play];
        self.isPlaying = YES;
        [self startProgressTimer];
    } else {
        self.isPlaying = NO;
    }

    [self updateNowPlayingInfo];
    [self notifyStateChanged];
}

- (void)startProgressTimer {
    [_progressTimer invalidate];
    _progressTimer = [NSTimer scheduledTimerWithTimeInterval:0.5
                                                      target:self
                                                    selector:@selector(onProgressTick)
                                                    userInfo:nil
                                                     repeats:YES];
}

- (void)onProgressTick {
    if (!_audioPlayer) return;
    self.currentTime = _audioPlayer.currentTime;
    if (_audioPlayer.duration > 1.0 && _audioPlayer.duration > self.duration) {
        self.duration = _audioPlayer.duration;
    }
    if ([self.delegate respondsToSelector:@selector(playerDidUpdateProgress:duration:)]) {
        [self.delegate playerDidUpdateProgress:self.currentTime duration:self.duration];
    }
    [[NSNotificationCenter defaultCenter] postNotificationName:CWPlayerProgressNotification object:self];
}

- (void)notifyStateChanged {
    if ([self.delegate respondsToSelector:@selector(playerDidChangeState:track:)]) {
        [self.delegate playerDidChangeState:self.isPlaying track:self.currentTrack];
    }
    [[NSNotificationCenter defaultCenter] postNotificationName:CWPlayerStateChangedNotification object:self];
}

- (void)togglePlayPause {
    if (!_audioPlayer) {
        if (self.currentTrack && !self.isBuffering) {
            [self playTrack:self.currentTrack];
        }
        return;
    }
    if (self.isPlaying) {
        [_audioPlayer pause];
        self.isPlaying = NO;
    } else {
        [_audioPlayer play];
        self.isPlaying = YES;
        [self startProgressTimer];
    }
    [self updateNowPlayingInfo];
    [self notifyStateChanged];
}

- (void)playNext {
    if (self.queue.count == 0 || !self.currentTrack) return;
    NSUInteger idx = [self.queue indexOfObject:self.currentTrack];
    if (idx == NSNotFound) {
        for (NSUInteger i = 0; i < self.queue.count; i++) {
            CWTrack *t = self.queue[i];
            if ([t.trackId isEqualToString:self.currentTrack.trackId]) {
                idx = i;
                break;
            }
        }
    }
    if (idx != NSNotFound && idx + 1 < self.queue.count) {
        CWTrack *next = self.queue[idx + 1];
        [[CWMusicStore sharedStore] addToHistory:next];
        [self playTrack:next inQueue:self.queue];
    } else if (self.queue.count > 0) {
        CWTrack *first = self.queue[0];
        [[CWMusicStore sharedStore] addToHistory:first];
        [self playTrack:first inQueue:self.queue];
    }
}

- (void)playPrevious {
    if (_audioPlayer && _audioPlayer.currentTime > 4.0) {
        [self seekToTime:0.0];
        return;
    }
    if (self.queue.count == 0 || !self.currentTrack) {
        [self seekToTime:0.0];
        return;
    }
    NSUInteger idx = [self.queue indexOfObject:self.currentTrack];
    if (idx == NSNotFound) {
        for (NSUInteger i = 0; i < self.queue.count; i++) {
            CWTrack *t = self.queue[i];
            if ([t.trackId isEqualToString:self.currentTrack.trackId]) {
                idx = i;
                break;
            }
        }
    }
    if (idx != NSNotFound && idx > 0) {
        CWTrack *prev = self.queue[idx - 1];
        [[CWMusicStore sharedStore] addToHistory:prev];
        [self playTrack:prev inQueue:self.queue];
    } else {
        [self seekToTime:0.0];
    }
}

- (void)seekToTime:(NSTimeInterval)time {
    if (_audioPlayer) {
        NSTimeInterval target = MAX(0.0, MIN(time, _audioPlayer.duration > 0 ? _audioPlayer.duration : self.duration));
        _audioPlayer.currentTime = target;
        self.currentTime = target;
        [self updateNowPlayingInfo];
        [self onProgressTick];
    }
}

- (void)stop {
    _playGeneration++;
    [_progressTimer invalidate];
    _progressTimer = nil;
    if (_audioPlayer) {
        [_audioPlayer stop];
        _audioPlayer.delegate = nil;
        _audioPlayer = nil;
    }
    self.isPlaying = NO;
    self.isBuffering = NO;
    [self notifyStateChanged];
}

#pragma mark - AVAudioPlayerDelegate

- (void)audioPlayerDidFinishPlaying:(AVAudioPlayer *)player successfully:(BOOL)flag {
    self.isPlaying = NO;
    [self notifyStateChanged];
    if (flag && self.queue.count > 1) {
        [self playNext];
    }
}

- (void)updateNowPlayingInfo {
    if (!self.currentTrack) return;
    
    if (NSClassFromString(@"MPNowPlayingInfoCenter")) {
        MPNowPlayingInfoCenter *center = [MPNowPlayingInfoCenter defaultCenter];
        NSMutableDictionary *info = [NSMutableDictionary dictionary];
        info[MPMediaItemPropertyTitle] = self.currentTrack.title ?: @"";
        info[MPMediaItemPropertyArtist] = self.currentTrack.artist ?: @"";
        info[MPMediaItemPropertyPlaybackDuration] = @(self.duration);
        info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = @(self.currentTime);
        info[MPNowPlayingInfoPropertyPlaybackRate] = @(self.isPlaying ? 1.0 : 0.0);
        center.nowPlayingInfo = info;
    }
}

@end
