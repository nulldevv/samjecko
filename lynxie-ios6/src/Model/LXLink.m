#import "LXLink.h"

@implementation LXLink

+ (instancetype)linkWithIndex:(NSUInteger)index title:(NSString *)title rawHref:(NSString *)rawHref baseURL:(NSURL *)baseURL
{
    LXLink *link = [[LXLink alloc] init];
    link.index = index;
    link.title = [title stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (link.title.length == 0) {
        link.title = rawHref;
    }
    link.rawHref = rawHref;
    if (rawHref.length > 0) {
        link.url = [[NSURL URLWithString:rawHref relativeToURL:baseURL] absoluteURL];
    }
    return link;
}

@end
