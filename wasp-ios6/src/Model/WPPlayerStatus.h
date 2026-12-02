// WPPlayerStatus.h - Playback state, volume, repeat and shuffle settings.
#import <Foundation/Foundation.h>

typedef NS_ENUM(NSInteger, WPPlayState) {
    WPPlayStateUndefined = 0,
    WPPlayStateStopped,
    WPPlayStatePlaying,
    WPPlayStatePaused,
};

typedef NS_ENUM(NSInteger, WPShuffleState) {
    WPShuffleStateOff = 0,
    WPShuffleStateShuffle,
    WPShuffleStateAutoDJ,
};

typedef NS_ENUM(NSInteger, WPRepeatMode) {
    WPRepeatModeNone = 0,
    WPRepeatModeAll,
    WPRepeatModeOne,
};

@interface WPPlayerStatus : NSObject

@property (nonatomic, assign) WPPlayState state;
@property (nonatomic, assign) NSInteger volume; // 0 to 100
@property (nonatomic, assign) BOOL isMuted;
@property (nonatomic, assign) WPShuffleState shuffleState;
@property (nonatomic, assign) WPRepeatMode repeatMode;
@property (nonatomic, assign) NSInteger positionMs;
@property (nonatomic, assign) NSInteger totalMs;

+ (instancetype)statusFromDictionary:(NSDictionary *)dict;
- (void)updateFromDictionary:(NSDictionary *)dict;
- (void)updatePositionFromDictionary:(NSDictionary *)dict;

- (NSString *)formattedPosition;
- (NSString *)formattedRemaining;
- (NSString *)formattedTotal;

@end
