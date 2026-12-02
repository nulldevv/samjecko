// WPLyrics.m - Model for plain or synced (LRC) lyrics.
#import "WPLyrics.h"

@implementation WPLyricsLine
@end

@implementation WPLyrics

+ (instancetype)lyricsFromString:(NSString *)rawString
{
    if (!rawString || [rawString length] == 0) return nil;

    WPLyrics *lyrics = [[WPLyrics alloc] init];
    lyrics.rawLyrics = rawString;

    NSMutableArray *parsedLines = [NSMutableArray array];
    NSArray *rawLines = [rawString componentsSeparatedByCharactersInSet:[NSCharacterSet newlineCharacterSet]];

    NSRegularExpression *regex = [NSRegularExpression regularExpressionWithPattern:@"^\\[(\\d{2}):(\\d{2})\\.(\\d{2,3})\\](.*)$"
                                                                           options:0
                                                                             error:nil];

    BOOL hasSynced = NO;
    for (NSString *line in rawLines) {
        NSString *trimmed = [line stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
        if ([trimmed length] == 0) continue;

        NSTextCheckingResult *match = [regex firstMatchInString:trimmed options:0 range:NSMakeRange(0, [trimmed length])];
        if (match) {
            hasSynced = YES;
            NSInteger minutes = [[trimmed substringWithRange:[match rangeAtIndex:1]] integerValue];
            NSInteger seconds = [[trimmed substringWithRange:[match rangeAtIndex:2]] integerValue];
            NSInteger millis = [[trimmed substringWithRange:[match rangeAtIndex:3]] integerValue];
            if ([match rangeAtIndex:3].length == 2) millis *= 10;

            NSInteger totalMs = (minutes * 60 + seconds) * 1000 + millis;
            NSString *content = [trimmed substringWithRange:[match rangeAtIndex:4]];

            WPLyricsLine *l = [[WPLyricsLine alloc] init];
            l.timeMs = totalMs;
            l.text = [content stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
            [parsedLines addObject:l];
        } else {
            WPLyricsLine *l = [[WPLyricsLine alloc] init];
            l.timeMs = 0;
            l.text = trimmed;
            [parsedLines addObject:l];
        }
    }

    lyrics.isSynced = hasSynced;
    lyrics.lines = [parsedLines copy];
    return lyrics;
}

- (NSInteger)activeLineIndexForPositionMs:(NSInteger)ms
{
    if (!self.isSynced || [self.lines count] == 0) return -1;

    NSInteger active = -1;
    for (NSInteger i = 0; i < (NSInteger)[self.lines count]; i++) {
        WPLyricsLine *line = self.lines[i];
        if (line.timeMs <= ms) {
            active = i;
        } else {
            break;
        }
    }
    return active;
}

@end
