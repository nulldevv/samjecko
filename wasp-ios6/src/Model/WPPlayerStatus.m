// WPPlayerStatus.m - Playback state, volume, repeat and shuffle settings.
#import "WPPlayerStatus.h"

#import "WPCommon.h"

@implementation WPPlayerStatus

+ (instancetype)statusFromDictionary:(NSDictionary *)dict
{
    WPPlayerStatus *status = [[WPPlayerStatus alloc] init];
    [status updateFromDictionary:dict];
    return status;
}

- (void)updateFromDictionary:(NSDictionary *)dict
{
    if (![dict isKindOfClass:[NSDictionary class]]) return;

    NSString *st = WPJSONText(dict[@"playerstate"]);
    if ([st isEqualToString:@"Playing"]) {
        self.state = WPPlayStatePlaying;
    } else if ([st isEqualToString:@"Paused"]) {
        self.state = WPPlayStatePaused;
    } else if ([st isEqualToString:@"Stopped"]) {
        self.state = WPPlayStateStopped;
    }

    if (WPJSONText(dict[@"playervolume"])) {
        self.volume = [WPJSONText(dict[@"playervolume"]) integerValue];
    }
    if (WPJSONText(dict[@"playermute"])) {
        self.isMuted = [WPJSONText(dict[@"playermute"]) boolValue];
    }

    NSString *sh = WPJSONText(dict[@"playershuffle"]);
    if ([sh isEqualToString:@"shuffle"]) {
        self.shuffleState = WPShuffleStateShuffle;
    } else if ([sh isEqualToString:@"autodj"]) {
        self.shuffleState = WPShuffleStateAutoDJ;
    } else {
        self.shuffleState = WPShuffleStateOff;
    }

    NSString *rp = WPJSONText(dict[@"playerrepeat"]);
    if ([rp isEqualToString:@"All"]) {
        self.repeatMode = WPRepeatModeAll;
    } else if ([rp isEqualToString:@"One"]) {
        self.repeatMode = WPRepeatModeOne;
    } else {
        self.repeatMode = WPRepeatModeNone;
    }
}

- (void)updatePositionFromDictionary:(NSDictionary *)dict
{
    if (![dict isKindOfClass:[NSDictionary class]]) return;
    if (WPJSONText(dict[@"current"])) {
        self.positionMs = [WPJSONText(dict[@"current"]) integerValue];
    }
    if (WPJSONText(dict[@"total"])) {
        self.totalMs = [WPJSONText(dict[@"total"]) integerValue];
    }
}

static NSString *FormatDuration(NSInteger ms)
{
    if (ms < 0) ms = 0;
    NSInteger sec = ms / 1000;
    NSInteger m = sec / 60;
    NSInteger s = sec % 60;
    return [NSString stringWithFormat:@"%ld:%02ld", (long)m, (long)s];
}

- (NSString *)formattedPosition
{
    return FormatDuration(self.positionMs);
}

- (NSString *)formattedRemaining
{
    NSInteger rem = self.totalMs - self.positionMs;
    return [NSString stringWithFormat:@"-%@", FormatDuration(rem)];
}

- (NSString *)formattedTotal
{
    return FormatDuration(self.totalMs);
}

@end
