// Networkless fixture for the actual playlist rewriter and proxy registry.
#import <Foundation/Foundation.h>
#import "TKMediaProxy.h"
#include <limits.h>

@interface TKMediaProxy (PlaylistTests)
- (NSString *)rewritePlaylist:(NSString *)text baseURL:(NSURL *)base viaDirectory:(BOOL)directory upstreamHeaders:(NSDictionary *)headers;
- (void)serveTarget:(NSString *)target method:(NSString *)method headers:(NSDictionary *)headers to:(int)fd;
@end

@interface TKTestProxy : TKMediaProxy
@property (nonatomic, strong) NSURL *observedURL;
@property (nonatomic, strong) NSDictionary *observedHeaders;
@end
@implementation TKTestProxy
- (void)relayURL:(NSURL *)url method:(NSString *)method headers:(NSDictionary *)headers upstream:(NSDictionary *)upstream viaDirectory:(BOOL)directory label:(NSString *)label to:(int)fd {
    self.observedURL = url; self.observedHeaders = upstream;
}
@end

static NSString *LocalTarget(NSString *value) {
    NSURL *u = [NSURL URLWithString:value];
    NSCAssert([u.host isEqualToString:@"127.0.0.1"], @"All playable references must stay in the local proxy");
    return u.query.length ? [u.path stringByAppendingFormat:@"?%@", u.query] : u.path;
}
static void Resolve(TKTestProxy *p, NSString *local, NSString *expected) {
    p.observedURL = nil;
    [p serveTarget:LocalTarget(local) method:@"GET" headers:@{} to:-1];
    NSCAssert([p.observedURL.absoluteString isEqualToString:expected], @"%@ != %@", p.observedURL, expected);
}

int main(void) {
    @autoreleasepool {
        TKTestProxy *p = [[TKTestProxy alloc] init];
        // Registration requires a started state; no socket is created or used.
        [p setValue:@(INT_MAX) forKey:@"listenFD"];
        [p setValue:@8080 forKey:@"port"];
        [p setValue:@"fixture" forKey:@"secret"];
        NSURL *old = [NSURL URLWithString:@"https://old.example/original/master.m3u8"];
        [p proxyURLForURL:old];
        NSURL *base = [NSURL URLWithString:@"https://cdn.example/new/manifest?token=one"];
        NSString *input = @"#EXTM3U\n#EXT-X-MAP:URI=\"init.mp4\"\n#EXT-X-KEY:METHOD=AES-128,URI=\"key.bin\"\n#EXTINF:6,\nsegment.ts?token=two\nplaylist.m3u8\nhttps://other.example/seg.ts\n";
        NSDictionary *fixtureHeaders = @{@"Cookie":@"fixture-cookie", @"Authorization":@"fixture-auth", @"User-Agent":@"fixture-agent"};
        NSString *output = [p rewritePlaylist:input baseURL:base viaDirectory:YES upstreamHeaders:fixtureHeaders];
        NSCAssert([output rangeOfString:@"#EXT-X-MAP:"].location != NSNotFound, @"Initialization segment tag must survive");
        NSMutableArray *media = [NSMutableArray array];
        NSRegularExpression *uri = [NSRegularExpression regularExpressionWithPattern:@"URI=\"([^\"]+)\"" options:0 error:NULL];
        for (NSString *line in [output componentsSeparatedByString:@"\n"]) {
            if ([line hasPrefix:@"#EXT-X-KEY:"] || [line hasPrefix:@"#EXT-X-MAP:"]) {
                NSTextCheckingResult *m = [uri firstMatchInString:line options:0 range:NSMakeRange(0,line.length)];
                NSCAssert(m != nil, @"URI attribute must survive");
                NSString *expected = [line hasPrefix:@"#EXT-X-KEY:"] ? @"https://cdn.example/new/key.bin" : @"https://cdn.example/new/init.mp4";
                Resolve(p,[line substringWithRange:[m rangeAtIndex:1]],expected);
                NSCAssert([p.observedHeaders[@"Cookie"] isEqualToString:@"fixture-cookie"], @"Same-origin media retains required headers");
            } else if (line.length && ![line hasPrefix:@"#"]) [media addObject:line];
        }
        NSCAssert(media.count == 3, @"All media URLs must survive");
        Resolve(p,media[0],@"https://cdn.example/new/segment.ts?token=two");
        NSCAssert([p.observedHeaders[@"Cookie"] isEqualToString:@"fixture-cookie"], @"Same-origin media retains required headers");
        Resolve(p,media[1],@"https://cdn.example/new/playlist.m3u8");
        Resolve(p,media[2],@"https://other.example/seg.ts");
        NSCAssert(!p.observedHeaders[@"Cookie"] && !p.observedHeaders[@"Authorization"] && p.observedHeaders[@"User-Agent"], @"Cross-origin CDN keeps media UA but no credentials");
        NSString *guest = [p proxyURLForURL:[NSURL URLWithString:@"https://cdn.example/new/key.bin"]];
        Resolve(p,guest,@"https://cdn.example/new/key.bin");
        NSCAssert(!p.observedHeaders[@"Cookie"], @"Guest entries must not inherit old account headers");
        [p setValue:@(-1) forKey:@"listenFD"];
        NSLog(@"PASS: playlist redirect base, nested playlist, init segment and local URI mapping");
    }
    return 0;
}
