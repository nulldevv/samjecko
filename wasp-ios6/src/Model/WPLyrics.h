// WPLyrics.h - Model for plain or synced (LRC) lyrics.
#import <Foundation/Foundation.h>

@interface WPLyricsLine : NSObject
@property (nonatomic, assign) NSInteger timeMs;
@property (nonatomic, copy) NSString *text;
@end

@interface WPLyrics : NSObject

@property (nonatomic, copy) NSString *rawLyrics;
@property (nonatomic, assign) BOOL isSynced;
@property (nonatomic, strong) NSArray *lines; // Array of WPLyricsLine

+ (instancetype)lyricsFromString:(NSString *)rawString;
- (NSInteger)activeLineIndexForPositionMs:(NSInteger)ms;

@end
