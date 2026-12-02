// WPTrack.m - Model representing the active or selected track.
#import "WPTrack.h"

#import "WPCommon.h"

@implementation WPTrack

+ (instancetype)trackFromDictionary:(NSDictionary *)dict
{
    if (![dict isKindOfClass:[NSDictionary class]]) return nil;

    WPTrack *track = [[WPTrack alloc] init];
    track.artist = WPJSONText(dict[@"artist"]) ?: @"";
    track.title = WPJSONText(dict[@"title"]) ?: @"";
    track.album = WPJSONText(dict[@"album"]) ?: @"";
    track.year = [NSString stringWithFormat:@"%@", WPJSONText(dict[@"year"]) ?: @""];
    track.path = WPJSONText(dict[@"path"]) ?: @"";

    if (WPJSONText(dict[@"genre"])) {
        track.genre = WPJSONText(dict[@"genre"]);
    }
    if (WPJSONText(dict[@"rating"])) {
        track.rating = [WPJSONText(dict[@"rating"]) integerValue];
    }
    return track;
}

- (void)updateWithDetailsDictionary:(NSDictionary *)dict
{
    if (![dict isKindOfClass:[NSDictionary class]]) return;
    if (WPJSONText(dict[@"genre"])) self.genre = WPJSONText(dict[@"genre"]);
    if (WPJSONText(dict[@"rating"])) self.rating = [WPJSONText(dict[@"rating"]) integerValue];
    if (WPJSONText(dict[@"year"])) self.year = [NSString stringWithFormat:@"%@", WPJSONText(dict[@"year"])];
}

@end
