// WPQueueItem.m - Track inside the Now Playing queue.
#import "WPQueueItem.h"

#import "WPCommon.h"

@implementation WPQueueItem

+ (instancetype)itemFromDictionary:(NSDictionary *)dict defaultIndex:(NSInteger)idx
{
    if (![dict isKindOfClass:[NSDictionary class]]) return nil;

    WPQueueItem *item = [[WPQueueItem alloc] init];
    item.index = WPJSONText(dict[@"index"]) ? [WPJSONText(dict[@"index"]) integerValue] : idx;
    item.title = WPJSONText(dict[@"title"]) ?: @"";
    item.artist = WPJSONText(dict[@"artist"]) ?: @"";
    item.album = WPJSONText(dict[@"album"]) ?: @"";
    item.durationMs = [WPJSONText(dict[@"duration"]) integerValue];
    return item;
}

- (NSString *)formattedDuration
{
    NSInteger sec = self.durationMs / 1000;
    return [NSString stringWithFormat:@"%ld:%02ld", (long)(sec / 60), (long)(sec % 60)];
}

@end
