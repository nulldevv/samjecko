#import <Foundation/Foundation.h>

@interface VBSubtitles : NSObject
+ (instancetype)subtitlesFromData:(NSData *)data;
- (NSString *)textAtTime:(NSTimeInterval)time;
@end
