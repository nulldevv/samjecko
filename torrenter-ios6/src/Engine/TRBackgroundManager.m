#import "TRBackgroundManager.h"
#import "TRCommon.h"
#import "TRSettings.h"
#import <AudioToolbox/AudioToolbox.h>

static NSData *TRCreateSilentWAVData(void)
{
    // Minimal 1-second 8000Hz 8-bit mono silent WAV (8044 bytes total)
    uint32_t sampleRate = 8000;
    uint32_t dataSize = sampleRate; // 1 second
    uint32_t fileSize = 36 + dataSize;
    NSMutableData *data = [NSMutableData dataWithCapacity:44 + dataSize];

    [data appendBytes:"RIFF" length:4];
    uint32_t fsBE = OSSwapHostToLittleInt32(fileSize);
    [data appendBytes:&fsBE length:4];
    [data appendBytes:"WAVEfmt " length:8];

    uint32_t fmtLen = OSSwapHostToLittleInt32(16);
    uint16_t fmtType = OSSwapHostToLittleInt16(1); // PCM
    uint16_t channels = OSSwapHostToLittleInt16(1); // Mono
    uint32_t sRate = OSSwapHostToLittleInt32(sampleRate);
    uint32_t byteRate = OSSwapHostToLittleInt32(sampleRate);
    uint16_t blockAlign = OSSwapHostToLittleInt16(1);
    uint16_t bitsPerSample = OSSwapHostToLittleInt16(8);

    [data appendBytes:&fmtLen length:4];
    [data appendBytes:&fmtType length:2];
    [data appendBytes:&channels length:2];
    [data appendBytes:&sRate length:4];
    [data appendBytes:&byteRate length:4];
    [data appendBytes:&blockAlign length:2];
    [data appendBytes:&bitsPerSample length:2];

    [data appendBytes:"data" length:4];
    uint32_t dsBE = OSSwapHostToLittleInt32(dataSize);
    [data appendBytes:&dsBE length:4];

    // 128 is center (silence) for 8-bit PCM
    NSMutableData *silence = [NSMutableData dataWithLength:dataSize];
    memset(silence.mutableBytes, 128, dataSize);
    [data appendData:silence];

    return [data copy];
}

@interface TRBackgroundManager () {
    AVAudioPlayer *_audioPlayer;
    UIBackgroundTaskIdentifier _bgTaskId;
}
@end

@implementation TRBackgroundManager

+ (instancetype)sharedManager
{
    static TRBackgroundManager *shared;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        shared = [[TRBackgroundManager alloc] init];
    });
    return shared;
}

- (instancetype)init
{
    self = [super init];
    if (self) {
        _bgTaskId = UIBackgroundTaskInvalid;
    }
    return self;
}

- (void)startBackgroundKeepalive
{
    if (![TRSettings sharedSettings].backgroundAudioKeepalive) return;

    if (_bgTaskId == UIBackgroundTaskInvalid) {
        _bgTaskId = [[UIApplication sharedApplication] beginBackgroundTaskWithExpirationHandler:^{
            [[UIApplication sharedApplication] endBackgroundTask:self->_bgTaskId];
            self->_bgTaskId = UIBackgroundTaskInvalid;
        }];
    }

    if (!_audioPlayer) {
        NSError *sessErr = nil;
        AVAudioSession *session = [AVAudioSession sharedInstance];
        [session setCategory:AVAudioSessionCategoryPlayback error:&sessErr];
        [session setActive:YES error:&sessErr];

        NSData *wavData = TRCreateSilentWAVData();
        _audioPlayer = [[AVAudioPlayer alloc] initWithData:wavData error:nil];
        _audioPlayer.numberOfLoops = -1; // loop indefinitely
        _audioPlayer.volume = 0.01;
        [_audioPlayer prepareToPlay];
        [_audioPlayer play];
        TRLog(@"Background audio keepalive started");
    }
}

- (void)stopBackgroundKeepalive
{
    if (_audioPlayer) {
        [_audioPlayer stop];
        _audioPlayer = nil;
        TRLog(@"Background audio keepalive stopped");
    }

    if (_bgTaskId != UIBackgroundTaskInvalid) {
        [[UIApplication sharedApplication] endBackgroundTask:_bgTaskId];
        _bgTaskId = UIBackgroundTaskInvalid;
    }
}

- (void)postCompletionNotificationForTorrent:(TRTorrent *)torrent
{
    if (![TRSettings sharedSettings].localNotificationsEnabled) return;

    UILocalNotification *notif = [[UILocalNotification alloc] init];
    notif.fireDate = [NSDate date];
    notif.alertBody = [NSString stringWithFormat:L(@"Download finished: %@"), torrent.name];
    notif.alertAction = L(@"Open");
    notif.soundName = UILocalNotificationDefaultSoundName;
    notif.userInfo = @{ @"infoHash": torrent.infoHashHex ?: @"" };

    [[UIApplication sharedApplication] scheduleLocalNotification:notif];
}

@end
