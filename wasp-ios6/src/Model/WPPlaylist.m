// WPPlaylist.m - Playlist model from MusicBee library.
#import "WPPlaylist.h"

#import "WPCommon.h"

@implementation WPPlaylist

+ (instancetype)playlistFromDictionary:(NSDictionary *)dict
{
    if (![dict isKindOfClass:[NSDictionary class]]) return nil;

    WPPlaylist *pl = [[WPPlaylist alloc] init];
    pl.name = WPJSONText(dict[@"name"]) ?: @"";
    pl.trackCount = [WPJSONText(dict[@"count"]) integerValue];
    return pl;
}

@end
