#import "VBSubtitles.h"
#import "CVCommon.h"

@interface VBSubtitleCue : NSObject
@property(nonatomic) NSTimeInterval start;
@property(nonatomic) NSTimeInterval end;
@property(nonatomic, copy) NSString *text;
@end

@implementation VBSubtitleCue
@end

@interface VBSubtitles ()
@property(nonatomic, copy) NSArray *cues;
@end

@implementation VBSubtitles

static NSTimeInterval VBSubtitleTime(NSString *stamp) {
  NSString *seconds = [stamp stringByReplacingOccurrencesOfString:@"," withString:@"."];
  NSTimeInterval time = 0;
  for (NSString *part in [seconds componentsSeparatedByString:@":"])
    time = time * 60 + part.doubleValue;
  return time;
}

+ (instancetype)subtitlesFromData:(NSData *)data {
  if (!data.length || data.length > 2 * 1024 * 1024)
    return nil;
  NSString *content = [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
  if (!content && data.length >= 2) {
    const unsigned char *bytes = data.bytes;
    if ((bytes[0] == 0xff && bytes[1] == 0xfe) || (bytes[0] == 0xfe && bytes[1] == 0xff))
      content = [[NSString alloc] initWithData:data encoding:NSUTF16StringEncoding];
  }
  if (!content)
    content = [[NSString alloc] initWithData:data encoding:NSWindowsCP1252StringEncoding];
  content = [[content stringByReplacingOccurrencesOfString:@"\r\n" withString:@"\n"]
      stringByReplacingOccurrencesOfString:@"\r" withString:@"\n"];
  if ([content hasPrefix:@"\uFEFF"])
    content = [content substringFromIndex:1];

  NSRegularExpression *timing = [NSRegularExpression regularExpressionWithPattern:
      @"^((?:[0-9]+:)?[0-5][0-9]:[0-5][0-9][.,][0-9]{3})[ \\t]+-->[ \\t]+((?:[0-9]+:)?[0-5][0-9]:[0-5][0-9][.,][0-9]{3})(?:[ \\t].*)?$"
      options:NSRegularExpressionAnchorsMatchLines error:nil];
  NSRegularExpression *markup = [NSRegularExpression regularExpressionWithPattern:@"<[^>]+>" options:0 error:nil];
  NSMutableArray *cues = [NSMutableArray array];
  NSArray *lines = [content componentsSeparatedByString:@"\n"];
  NSCharacterSet *spaces = [NSCharacterSet whitespaceCharacterSet];
  NSUInteger index = 0;
  while (index < lines.count) {
    NSString *line = [lines[index++] stringByTrimmingCharactersInSet:spaces];
    if ([line isEqualToString:@"NOTE"] || [line hasPrefix:@"NOTE "] || [line hasPrefix:@"NOTE\t"] ||
        [line isEqualToString:@"STYLE"] || [line isEqualToString:@"REGION"]) {
      while (index < lines.count && [lines[index] stringByTrimmingCharactersInSet:spaces].length) index++;
      continue;
    }
    NSTextCheckingResult *match = [timing firstMatchInString:line options:0 range:NSMakeRange(0, line.length)];
    if (!match)
      continue;
    NSTimeInterval start = VBSubtitleTime([line substringWithRange:[match rangeAtIndex:1]]);
    NSTimeInterval end = VBSubtitleTime([line substringWithRange:[match rangeAtIndex:2]]);
    NSMutableArray *body = [NSMutableArray array];
    while (index < lines.count) {
      NSString *text = lines[index++];
      if (![text stringByTrimmingCharactersInSet:spaces].length)
        break;
      [body addObject:[markup stringByReplacingMatchesInString:text options:0 range:NSMakeRange(0, text.length) withTemplate:@""]];
    }
    NSString *text = [body componentsJoinedByString:@"\n"];
    for (NSArray *entity in @[@[@"&lt;", @"<"], @[@"&gt;", @">"], @[@"&nbsp;", @" "],
                              @[@"&quot;", @"\""], @[@"&amp;", @"&"]])
      text = [text stringByReplacingOccurrencesOfString:entity[0] withString:entity[1]];
    if (end > start && [text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]].length) {
      VBSubtitleCue *cue = [VBSubtitleCue new];
      cue.start = start;
      cue.end = end;
      cue.text = text;
      [cues addObject:cue];
    }
  }
  if (!cues.count)
    return nil;
  [cues sortUsingComparator:^NSComparisonResult(VBSubtitleCue *left, VBSubtitleCue *right) {
    if (left.start == right.start) return NSOrderedSame;
    return left.start < right.start ? NSOrderedAscending : NSOrderedDescending;
  }];
  VBSubtitles *subtitles = [VBSubtitles new];
  subtitles.cues = cues;
  return subtitles;
}

- (NSString *)textAtTime:(NSTimeInterval)time {
  if (!isfinite(time) || time < 0)
    return nil;
  NSMutableArray *visible = [NSMutableArray array];
  for (VBSubtitleCue *cue in self.cues) {
    if (cue.start > time)
      break;
    if (time < cue.end)
      [visible addObject:cue.text];
  }
  return visible.count ? [visible componentsJoinedByString:@"\n"] : nil;
}
@end
