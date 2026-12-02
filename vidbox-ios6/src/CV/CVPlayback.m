#import "CVPlayback.h"
#import "CVMediaProxy.h"
#import "CVSettings.h"
#import "CVCommon.h"

@implementation CVVariant

- (NSString *)title
{
    if (self.height > 0) {
        return [NSString stringWithFormat:@"%ldp", (long)self.height];
    }
    return self.name ?: @"Video";
}

- (NSString *)qualityKey
{
    if (self.height > 0) {
        return [NSString stringWithFormat:@"%ld", (long)self.height];
    }
    return @"auto";
}

@end

@implementation CVPlayback

static NSDictionary *CVMediaAttributes(NSString *body) {
    static NSRegularExpression *attributes;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        attributes = [NSRegularExpression regularExpressionWithPattern:@"(?:^|,)([A-Z0-9-]+)=(\"[^\"]*\"|[^,]*)" options:0 error:NULL];
    });
    NSMutableDictionary *values = [NSMutableDictionary dictionary];
    for (NSTextCheckingResult *r in [attributes matchesInString:body options:0 range:NSMakeRange(0, body.length)]) {
        NSString *value = [body substringWithRange:[r rangeAtIndex:2]];
        if ([value hasPrefix:@"\""] && value.length >= 2) value = [value substringWithRange:NSMakeRange(1, value.length - 2)];
        values[[body substringWithRange:[r rangeAtIndex:1]]] = value;
    }
    return values;
}

// Select within each audio group. Keep the original group when the requested dub is absent.
+ (NSString *)playlist:(NSString *)text preferringAudioLanguage:(NSString *)language
{
    if (!text.length || !language.length) return text;
    NSArray *lines = [text componentsSeparatedByString:@"\n"];
    NSMutableDictionary *selected = [NSMutableDictionary dictionary];
    NSMutableDictionary *groups = [NSMutableDictionary dictionary];
    for (NSUInteger i = 0; i < lines.count; i++) {
        NSString *line = [lines[i] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        if (![line hasPrefix:@"#EXT-X-MEDIA:"]) continue;
        NSDictionary *values = CVMediaAttributes([line substringFromIndex:13]);
        if (![values[@"TYPE"] isEqualToString:@"AUDIO"] || ![values[@"GROUP-ID"] length]) continue;
        NSString *group = values[@"GROUP-ID"];
        groups[@(i)] = group;
        NSString *code = [values[@"LANGUAGE"] lowercaseString];
        NSString *name = [values[@"NAME"] lowercaseString] ?: @"";
        BOOL english = [language isEqualToString:@"en"];
        BOOL matches = [code isEqualToString:language] || [code hasPrefix:[language stringByAppendingString:@"-"]];
        if (!code.length) matches = english ? ([name rangeOfString:@"english"].location != NSNotFound) : ([name rangeOfString:@"spanish"].location != NSNotFound || [name rangeOfString:@"español"].location != NSNotFound);
        if (matches && !selected[group]) selected[group] = @(i);
    }
    NSMutableArray *output = [NSMutableArray array];
    for (NSUInteger i = 0; i < lines.count; i++) {
        NSString *group = groups[@(i)];
        NSNumber *choice = group ? selected[group] : nil;
        if (choice && choice.unsignedIntegerValue != i) continue;
        NSString *line = lines[i];
        if (choice) {
            NSRegularExpression *flags = [NSRegularExpression regularExpressionWithPattern:@",(?:DEFAULT|AUTOSELECT)=[^,\r\n]*" options:0 error:NULL];
            line = [flags stringByReplacingMatchesInString:line options:0 range:NSMakeRange(0, line.length) withTemplate:@""];
            line = [[line stringByTrimmingCharactersInSet:[NSCharacterSet newlineCharacterSet]] stringByAppendingString:@",DEFAULT=YES,AUTOSELECT=YES"];
        }
        [output addObject:line];
    }
    return [output componentsJoinedByString:@"\n"];
}

+ (BOOL)is64BitDevice
{
#if defined(__arm64__) || defined(__aarch64__)
    return YES;
#else
    return NO;
#endif
}

+ (BOOL)deviceCanPlay:(CVVariant *)variant
{
    if (!variant) return NO;
    if ([self is64BitDevice]) {
        // Modern devices decode up to 1080p60 easily
        return variant.height <= 1080;
    }
    // iPad 2 / iPhone 4S: H.264 Main@3.1 up to 720p30, bitrate <= ~2.8 Mbps
    if (variant.height > 720) return NO;
    if (variant.bandwidth > 3200000) return NO;
    return YES;
}

+ (CVVariant *)variantFrom:(NSArray<CVVariant *> *)variants forQuality:(NSString *)quality
{
    if (!variants.count || !quality.length || [quality isEqualToString:@"auto"]) return nil;
    NSInteger targetH = [quality integerValue];
    if (targetH <= 0) return nil;

    CVVariant *best = nil;
    NSInteger minDiff = 100000;
    for (CVVariant *v in variants) {
        NSInteger diff = labs(v.height - targetH);
        if (diff < minDiff) {
            minDiff = diff;
            best = v;
        }
    }
    return best;
}

+ (NSArray<CVVariant *> *)variantsFromMaster:(NSString *)text baseURL:(NSURL *)base audioRenditions:(NSArray **)audioRenditions captionRenditions:(NSDictionary **)captionRenditions
{
    if (!text.length) return @[];

    NSMutableArray<CVVariant *> *variants = [NSMutableArray array];
    NSMutableArray *audios = [NSMutableArray array];
    NSMutableDictionary *captions = [NSMutableDictionary dictionary];

    NSArray *lines = [text componentsSeparatedByCharactersInSet:[NSCharacterSet newlineCharacterSet]];
    NSUInteger count = lines.count;

    // Pattern for attributes in #EXT-X-STREAM-INF
    NSRegularExpression *resRegex = [NSRegularExpression regularExpressionWithPattern:@"RESOLUTION=(\\d+)x(\\d+)" options:0 error:NULL];
    NSRegularExpression *bwRegex = [NSRegularExpression regularExpressionWithPattern:@"BANDWIDTH=(\\d+)" options:0 error:NULL];
    NSRegularExpression *codecRegex = [NSRegularExpression regularExpressionWithPattern:@"CODECS=\"([^\"]+)\"" options:0 error:NULL];
    NSRegularExpression *uriRegex = [NSRegularExpression regularExpressionWithPattern:@"(?:[:,])URI=\"([^\"]+)\"" options:0 error:NULL];

    for (NSUInteger i = 0; i < count; i++) {
        NSString *line = [lines[i] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];

        if ([line hasPrefix:@"#EXT-X-MEDIA:"]) {
            NSDictionary *attributes = CVMediaAttributes([line substringFromIndex:13]);
            NSString *type = attributes[@"TYPE"];
            NSString *group = attributes[@"GROUP-ID"];
            NSString *location = attributes[@"URI"];
            NSURL *uri = location.length ? [[NSURL URLWithString:location relativeToURL:base] absoluteURL] : nil;
            if ([type isEqualToString:@"AUDIO"] && uri) {
                [audios addObject:uri];
            } else if (group.length && [type isEqualToString:@"SUBTITLES"]) {
                NSString *proxied = uri ? [[CVMediaProxy shared] proxyURLForURL:uri] : nil;
                NSTextCheckingResult *match = [uriRegex firstMatchInString:line options:0 range:NSMakeRange(0, line.length)];
                if (!proxied.length || !match) continue;
                NSMutableArray *renditions = captions[group] ?: [NSMutableArray array];
                [renditions addObject:[line stringByReplacingCharactersInRange:[match rangeAtIndex:1] withString:proxied]];
                captions[group] = renditions;
            }
            continue;
        }

        // Video variant stream
        if ([line hasPrefix:@"#EXT-X-STREAM-INF:"]) {
            CVVariant *v = [[CVVariant alloc] init];

            NSTextCheckingResult *bwMatch = [bwRegex firstMatchInString:line options:0 range:NSMakeRange(0, line.length)];
            if (bwMatch) v.bandwidth = [[line substringWithRange:[bwMatch rangeAtIndex:1]] integerValue];

            NSTextCheckingResult *resMatch = [resRegex firstMatchInString:line options:0 range:NSMakeRange(0, line.length)];
            if (resMatch) {
                v.width = [[line substringWithRange:[resMatch rangeAtIndex:1]] integerValue];
                v.height = [[line substringWithRange:[resMatch rangeAtIndex:2]] integerValue];
            }

            NSTextCheckingResult *codecMatch = [codecRegex firstMatchInString:line options:0 range:NSMakeRange(0, line.length)];
            if (codecMatch) v.codecs = [line substringWithRange:[codecMatch rangeAtIndex:1]];
            NSDictionary *attributes = CVMediaAttributes([line substringFromIndex:18]);
            v.subtitleGroup = attributes[@"SUBTITLES"];

            // The next non-empty non-# line is the variant URL
            NSUInteger j = i + 1;
            while (j < count) {
                NSString *nextLine = [lines[j] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
                if (nextLine.length && ![nextLine hasPrefix:@"#"]) {
                    v.url = [[NSURL URLWithString:nextLine relativeToURL:base] absoluteURL].absoluteString;
                    if (v.url.length) [variants addObject:v];
                    i = j;
                    break;
                }
                j++;
            }
        }
    }

    // Sort descending by height / bandwidth
    [variants sortUsingComparator:^NSComparisonResult(CVVariant *a, CVVariant *b) {
        if (a.height > b.height) return NSOrderedAscending;
        if (a.height < b.height) return NSOrderedDescending;
        if (a.bandwidth > b.bandwidth) return NSOrderedAscending;
        if (a.bandwidth < b.bandwidth) return NSOrderedDescending;
        return NSOrderedSame;
    }];

    if (audioRenditions) *audioRenditions = audios;
    if (captionRenditions) *captionRenditions = captions;

    return variants;
}

+ (NSString *)masterPlaylistForVariants:(NSArray<CVVariant *> *)variants startingWith:(CVVariant *)first audioPlaylistURL:(NSString *)audioURL captionRenditions:(NSDictionary *)captionRenditions
{
    BOOL nativeCaptions = [[[UIDevice currentDevice] systemVersion] integerValue] >= 6;
    NSMutableSet *groups = [NSMutableSet set];
    NSMutableArray *captionLines = [NSMutableArray array];
    if (nativeCaptions) {
        for (CVVariant *v in variants) {
            NSString *group = v.subtitleGroup;
            if (!group.length || ![self deviceCanPlay:v] || [groups containsObject:group]) continue;
            NSArray *renditions = captionRenditions[group];
            if (!renditions.count) continue;
            [groups addObject:group];
            [captionLines addObjectsFromArray:renditions];
        }
    }
    NSMutableString *m = [NSMutableString stringWithFormat:@"#EXTM3U\n#EXT-X-VERSION:%d\n", captionLines.count ? 5 : 3];
    for (NSString *line in captionLines) [m appendFormat:@"%@\n", line];

    if (audioURL.length) {
        [m appendFormat:@"#EXT-X-MEDIA:TYPE=AUDIO,GROUP-ID=\"audio\",NAME=\"English\",DEFAULT=YES,AUTOSELECT=YES,URI=\"%@\"\n", audioURL];
    }

    // If a specific starting rendition was requested, place it first
    NSMutableArray *ordered = [variants mutableCopy];
    if (first && [ordered containsObject:first]) {
        [ordered removeObject:first];
        [ordered insertObject:first atIndex:0];
    }

    for (CVVariant *v in ordered) {
        if (![self deviceCanPlay:v]) continue;
        NSMutableString *media = [NSMutableString stringWithString:audioURL.length ? @",AUDIO=\"audio\"" : @""];
        if (v.subtitleGroup.length && [groups containsObject:v.subtitleGroup])
            [media appendFormat:@",SUBTITLES=\"%@\"", v.subtitleGroup];
        [m appendFormat:@"#EXT-X-STREAM-INF:PROGRAM-ID=1,BANDWIDTH=%ld,RESOLUTION=%ldx%ld%@\n%@\n",
         (long)v.bandwidth, (long)v.width, (long)v.height, media, v.url];
    }

    return [m copy];
}

@end
