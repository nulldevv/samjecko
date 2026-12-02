#import "OGLocalAuthServer.h"
#import "OGCommon.h"
#import "TNUtils.h"
#include <sys/types.h>
#include <sys/socket.h>
#include <netinet/in.h>
#include <arpa/inet.h>
#include <ifaddrs.h>
#include <net/if.h>
#include <unistd.h>
#include <string.h>
#include <errno.h>

@interface OGLocalAuthServer ()
@property (nonatomic, readwrite) BOOL isRunning;
@property (nonatomic, readwrite) uint16_t port;
@property (nonatomic, readwrite, copy) NSString *localAddress;
@property (nonatomic, copy) OGLocalAuthReceiveBlock onToken;
@property (nonatomic) int listenFd;
@end

@implementation OGLocalAuthServer

+ (NSString *)wifiIPAddress
{
    NSString *address = @"127.0.0.1";
    struct ifaddrs *interfaces = NULL;
    if (getifaddrs(&interfaces) == 0) {
        for (struct ifaddrs *addr = interfaces; addr != NULL; addr = addr->ifa_next) {
            if (!addr->ifa_addr || addr->ifa_addr->sa_family != AF_INET) continue;
            if ((addr->ifa_flags & IFF_UP) == 0 || (addr->ifa_flags & IFF_LOOPBACK) != 0) continue;
            NSString *name = [NSString stringWithUTF8String:addr->ifa_name];
            if ([name isEqualToString:@"en0"] || [name isEqualToString:@"en1"] || [address isEqualToString:@"127.0.0.1"]) {
                char buf[INET_ADDRSTRLEN];
                const struct sockaddr_in *sin = (const struct sockaddr_in *)addr->ifa_addr;
                if (inet_ntop(AF_INET, &sin->sin_addr, buf, sizeof(buf))) {
                    address = [NSString stringWithUTF8String:buf];
                    if ([name isEqualToString:@"en0"]) break;
                }
            }
        }
        freeifaddrs(interfaces);
    }
    return address;
}

- (NSString *)serverURLString
{
    if (!self.isRunning || !self.localAddress.length) return nil;
    return [NSString stringWithFormat:@"http://%@:%u/", self.localAddress, (unsigned int)self.port];
}

- (instancetype)init
{
    self = [super init];
    if (self) {
        _listenFd = -1;
    }
    return self;
}

- (void)dealloc
{
    [self stop];
}

- (BOOL)startOnPreferredPort:(uint16_t)preferredPort onToken:(OGLocalAuthReceiveBlock)onToken
{
    [self stop];
    self.onToken = onToken;

    int fd = socket(AF_INET, SOCK_STREAM, 0);
    if (fd < 0) return NO;
    int yes = 1;
    setsockopt(fd, SOL_SOCKET, SO_REUSEADDR, &yes, sizeof(yes));

    struct sockaddr_in sa;
    memset(&sa, 0, sizeof(sa));
    sa.sin_len = sizeof(sa);
    sa.sin_family = AF_INET;
    sa.sin_addr.s_addr = htonl(INADDR_ANY);
    sa.sin_port = htons(preferredPort);

    if (bind(fd, (struct sockaddr *)&sa, sizeof(sa)) != 0) {
        sa.sin_port = 0; // ephemeral fallback
        if (bind(fd, (struct sockaddr *)&sa, sizeof(sa)) != 0) {
            close(fd);
            return NO;
        }
    }
    if (listen(fd, 8) != 0) {
        close(fd);
        return NO;
    }

    socklen_t slen = sizeof(sa);
    if (getsockname(fd, (struct sockaddr *)&sa, &slen) == 0) {
        self.port = ntohs(sa.sin_port);
    } else {
        self.port = preferredPort;
    }
    self.localAddress = [OGLocalAuthServer wifiIPAddress];
    self.listenFd = fd;
    self.isRunning = YES;

    [NSThread detachNewThreadSelector:@selector(acceptLoop) toTarget:self withObject:nil];
    return YES;
}

- (void)stop
{
    self.isRunning = NO;
    int fd = self.listenFd;
    self.listenFd = -1;
    if (fd >= 0) {
        shutdown(fd, SHUT_RDWR);
        close(fd);
    }
}

- (void)acceptLoop
{
    @autoreleasepool {
        while (self.isRunning && self.listenFd >= 0) {
            struct sockaddr_in client;
            socklen_t clen = sizeof(client);
            int cfd = accept(self.listenFd, (struct sockaddr *)&client, &clen);
            if (cfd < 0) {
                if (errno == EINTR && self.isRunning) continue;
                break;
            }
            @autoreleasepool {
                [self handleClient:cfd];
            }
            close(cfd);
        }
    }
}

- (NSString *)htmlPageWithBanner:(NSString *)banner error:(BOOL)isError
{
    NSString *bannerHTML = @"";
    if (banner.length) {
        NSString *bg = isError ? @"#4b1d24" : @"#1c3d28";
        NSString *fg = isError ? @"#ff8a8a" : @"#8dffad";
        bannerHTML = [NSString stringWithFormat:@"<div style='padding:12px;border-radius:8px;margin-bottom:14px;background:%@;color:%@;font-weight:bold;'>%@</div>", bg, fg, banner];
    }
    return [NSString stringWithFormat:
        @"<!DOCTYPE html><html><head><meta charset='utf-8'/>"
        @"<meta name='viewport' content='width=device-width,initial-scale=1'/>"
        @"<title>OGrind Sign-In Handoff</title>"
        @"<style>"
        @"body{margin:0;background:#121215;color:#f3f3f6;font-family:-apple-system,BlinkMacSystemFont,Segoe UI,Roboto,sans-serif;padding:24px;}"
        @".wrap{max-width:480px;margin:0 auto;background:#1c1c23;border:1px solid #343442;border-radius:14px;padding:22px;}"
        @"h1{margin:0 0 6px 0;font-size:22px;color:#ffb300;}"
        @"p{color:#b6b6c4;font-size:14px;line-height:1.45;}"
        @"label{display:block;font-size:13px;font-weight:600;margin:14px 0 6px 0;color:#e5e5ef;}"
        @"select,textarea{width:100%%;box-sizing:border-box;background:#101014;color:#fff;border:1px solid #404050;border-radius:8px;padding:10px;font-size:14px;}"
        @"textarea{min-height:110px;font-family:monospace;}"
        @"button{margin-top:16px;width:100%%;padding:13px;border:none;border-radius:9px;background:#ffb300;color:#121215;font-size:16px;font-weight:700;cursor:pointer;}"
        @"code{background:#101014;padding:2px 5px;border-radius:4px;color:#ffd54f;}"
        @"</style></head><body>"
        @"<div class='wrap'>"
        @"<h1>OGrind Token Handoff</h1>"
        @"<p>Send an OAuth access token directly to your iOS device over local Wi-Fi. Obtain a Google OAuth token (<code>ya29...</code>) using the Open Grind WebExtension or desktop helper.</p>"
        @"%@"
        @"<form method='POST' action='/submit'>"
        @"<label for='kind'>Token Type</label>"
        @"<select id='kind' name='kind'>"
        @"<option value='google'>Google OAuth Access Token (ya29...)</option>"
        @"<option value='facebook'>Facebook Access Token (EA...)</option>"
        @"<option value='authtoken'>Direct Session Refresh Token</option>"
        @"</select>"
        @"<label for='token'>Token</label>"
        @"<textarea id='token' name='token' placeholder='Paste token here...' required></textarea>"
        @"<button type='submit'>Send to iOS Device</button>"
        @"</form></div></body></html>",
        bannerHTML];
}

- (void)sendHTTPResponse:(int)cfd status:(NSString *)status contentType:(NSString *)ct body:(NSString *)body
{
    NSData *bodyData = [body dataUsingEncoding:NSUTF8StringEncoding] ?: [NSData data];
    NSString *head = [NSString stringWithFormat:
                      @"HTTP/1.1 %@\r\nContent-Type: %@; charset=utf-8\r\nContent-Length: %lu\r\nConnection: close\r\n\r\n",
                      status, ct, (unsigned long)bodyData.length];
    NSData *headData = [head dataUsingEncoding:NSUTF8StringEncoding];
    send(cfd, headData.bytes, headData.length, 0);
    if (bodyData.length) send(cfd, bodyData.bytes, bodyData.length, 0);
}

- (void)handleClient:(int)cfd
{
    struct timeval tv;
    tv.tv_sec = 5;
    tv.tv_usec = 0;
    setsockopt(cfd, SOL_SOCKET, SO_RCVTIMEO, &tv, sizeof(tv));

    NSMutableData *buf = [NSMutableData data];
    uint8_t tmp[4096];
    NSUInteger headerEnd = NSNotFound;
    NSInteger contentLength = 0;
    for (;;) {
        ssize_t n = recv(cfd, tmp, sizeof(tmp), 0);
        if (n <= 0) break;
        [buf appendBytes:tmp length:(NSUInteger)n];
        if (headerEnd == NSNotFound) {
            const uint8_t *b = buf.bytes;
            for (NSUInteger i = 0; i + 3 < buf.length; i++) {
                if (b[i] == '\r' && b[i + 1] == '\n' && b[i + 2] == '\r' && b[i + 3] == '\n') {
                    headerEnd = i + 4;
                    NSString *headStr = [[NSString alloc] initWithBytes:b length:i encoding:NSISOLatin1StringEncoding] ?: @"";
                    for (NSString *line in [headStr componentsSeparatedByString:@"\r\n"]) {
                        if ([[line lowercaseString] hasPrefix:@"content-length:"]) {
                            contentLength = [[line substringFromIndex:15] integerValue];
                        }
                    }
                    break;
                }
            }
        }
        if (headerEnd != NSNotFound && (NSInteger)(buf.length - headerEnd) >= contentLength) break;
        if (buf.length > 65536) break;
    }

    if (headerEnd == NSNotFound) {
        [self sendHTTPResponse:cfd status:@"400 Bad Request" contentType:@"text/plain" body:@"Bad Request"];
        return;
    }

    NSString *headStr = [[NSString alloc] initWithBytes:buf.bytes length:headerEnd - 4 encoding:NSISOLatin1StringEncoding] ?: @"";
    NSArray *lines = [headStr componentsSeparatedByString:@"\r\n"];
    NSString *reqLine = lines.count ? [lines objectAtIndex:0] : @"";
    NSArray *parts = [reqLine componentsSeparatedByString:@" "];
    NSString *method = parts.count > 0 ? [parts objectAtIndex:0] : @"GET";
    NSString *path = parts.count > 1 ? [parts objectAtIndex:1] : @"/";

    if ([method isEqualToString:@"POST"] && [path hasPrefix:@"/submit"]) {
        NSData *bodyData = [NSData dataWithBytes:(const uint8_t *)buf.bytes + headerEnd length:buf.length - headerEnd];
        NSString *bodyStr = [[NSString alloc] initWithData:bodyData encoding:NSUTF8StringEncoding] ?: @"";
        NSDictionary *fields = [TNUtils parseQuery:bodyStr];
        NSString *kind = [fields objectForKey:@"kind"] ?: @"google";
        NSString *token = [[fields objectForKey:@"token"] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        if (token.length < 8) {
            [self sendHTTPResponse:cfd status:@"200 OK" contentType:@"text/html"
                              body:[self htmlPageWithBanner:@"Please paste a valid token." error:YES]];
            return;
        }
        [self sendHTTPResponse:cfd status:@"200 OK" contentType:@"text/html"
                          body:[self htmlPageWithBanner:@"Token sent to your iOS device! You can close this page." error:NO]];
        OGLocalAuthReceiveBlock cb = self.onToken;
        if (cb) {
            OGMain(^{ cb(kind, token); });
        }
        return;
    }

    [self sendHTTPResponse:cfd status:@"200 OK" contentType:@"text/html" body:[self htmlPageWithBanner:nil error:NO]];
}

@end
