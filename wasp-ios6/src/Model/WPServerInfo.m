// WPServerInfo.m - MusicBee server information (discovered or configured).
#import "WPServerInfo.h"

@implementation WPServerInfo

+ (instancetype)serverWithName:(NSString *)name host:(NSString *)host port:(NSInteger)port
{
    WPServerInfo *info = [[WPServerInfo alloc] init];
    info.name = name ?: @"MusicBee PC";
    info.host = host ?: @"";
    info.port = port > 0 ? port : 3000;
    return info;
}

- (BOOL)isEqual:(id)object
{
    if (self == object) return YES;
    if (![object isKindOfClass:[WPServerInfo class]]) return NO;
    WPServerInfo *other = (WPServerInfo *)object;
    return [self.host isEqualToString:other.host] && self.port == other.port;
}

- (NSUInteger)hash
{
    return [self.host hash] ^ self.port;
}

@end
