#import <Foundation/Foundation.h>
#import <AVFoundation/AVFoundation.h>
#import <MediaPlayer/MediaPlayer.h>
#import "CWTrack.h"

extern NSString * const CWPlayerStateChangedNotification;
extern NSString * const CWPlayerProgressNotification;

@protocol CWPlayerDelegate <NSObject>
@optional
- (void)playerDidUpdateProgress:(NSTimeInterval)current duration:(NSTimeInterval)duration;
- (void)playerDidChangeState:(BOOL)isPlaying track:(CWTrack *)track;
@end

@interface CWPlayerManager : NSObject <AVAudioPlayerDelegate>

@property (nonatomic, weak) id<CWPlayerDelegate> delegate;
@property (nonatomic, strong, readonly) CWTrack *currentTrack;
@property (nonatomic, strong) NSArray *queue;
@property (nonatomic, readonly) BOOL isPlaying;
@property (nonatomic, readonly) BOOL isBuffering;
@property (nonatomic, readonly) NSTimeInterval currentTime;
@property (nonatomic, readonly) NSTimeInterval duration;

+ (instancetype)sharedManager;
- (void)playTrack:(CWTrack *)track;
- (void)playTrack:(CWTrack *)track inQueue:(NSArray *)queue;
- (void)playNext;
- (void)playPrevious;
- (void)togglePlayPause;
- (void)seekToTime:(NSTimeInterval)time;
- (void)stop;

@end
