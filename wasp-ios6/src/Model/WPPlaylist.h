// WPPlaylist.h - Playlist model from MusicBee library.
#import <Foundation/Foundation.h>

@interface WPPlaylist : NSObject

@property (nonatomic, copy) NSString *name;
@property (nonatomic, assign) NSInteger trackCount;

+ (instancetype)playlistFromDictionary:(NSDictionary *)dict;

@end
