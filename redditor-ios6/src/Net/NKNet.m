#import "NKNet.h"
#import "TNHTTPRequest.h"
#import "TNTLSSocket.h"
#import <CommonCrypto/CommonDigest.h>

@implementation NKResponse
- (id)json {
    if (!self.body.length) return nil;
    return [NSJSONSerialization JSONObjectWithData:self.body options:0 error:nil];
}
- (NSString *)text {
    if (!self.body) return nil;
    return [[NSString alloc] initWithData:self.body encoding:NSUTF8StringEncoding];
}
@end

NSString *NKURLEncode(NSString *s) {
    if (!s) return @"";
    CFStringRef r = CFURLCreateStringByAddingPercentEscapes(NULL, (__bridge CFStringRef)s, NULL, CFSTR("!*'();:@&=+$,/?%#[]"), kCFStringEncodingUTF8);
    return CFBridgingRelease(r);
}

NSString *NKFormEncode(NSDictionary *fields) {
    NSMutableArray *parts = [NSMutableArray array];
    for (NSString *k in fields) {
        [parts addObject:[NSString stringWithFormat:@"%@=%@", NKURLEncode(k), NKURLEncode([NSString stringWithFormat:@"%@", fields[k]])]];
    }
    return [parts componentsJoinedByString:@"&"];
}

NSString *NKBase64(NSData *data) {
    static const char table[] = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
    const uint8_t *bytes = data.bytes;
    NSUInteger length = data.length;
    NSMutableString *out = [NSMutableString stringWithCapacity:(length + 2) / 3 * 4];
    for (NSUInteger i = 0; i < length; i += 3) {
        uint32_t v = (uint32_t)bytes[i] << 16;
        if (i + 1 < length) v |= (uint32_t)bytes[i + 1] << 8;
        if (i + 2 < length) v |= bytes[i + 2];
        [out appendFormat:@"%c%c", table[(v >> 18) & 63], table[(v >> 12) & 63]];
        [out appendFormat:@"%c", i + 1 < length ? table[(v >> 6) & 63] : '='];
        [out appendFormat:@"%c", i + 2 < length ? table[v & 63] : '='];
    }
    return out;
}

static NKResponse *NKRun(NSString *method, NSString *urlString, NSDictionary *headers, NSData *body,
                         NSTimeInterval timeout, void (^onData)(NSData *)) {
    NKResponse *out = [[NKResponse alloc] init];
    NSURL *url = [NSURL URLWithString:urlString];
    NSString *m = method.length ? [method uppercaseString] : @"GET";
    NSDictionary *h = headers;
    NSData *b = body;
    for (int hop = 0; hop < 6; hop++) {
        if (!url.host.length) {
            out.error = [NSError errorWithDomain:@"NKNet" code:-1 userInfo:@{NSLocalizedDescriptionKey: [NSString stringWithFormat:@"Bad URL: %@", urlString]}];
            return out;
        }
        TNHTTPRequest *r = [[TNHTTPRequest alloc] initWithMethod:m URL:url];
        r.headers = h;
        r.body = b;
        r.connectTimeout = 15;
        r.readTimeout = timeout > 0 ? timeout : 30;
        if (onData) r.onData = onData;
        __block NSError *err = nil;
        r.onComplete = ^(NSError *e) { err = e; };
        [r runSynchronously];
        out.finalURL = url;
        if (err) { out.error = err; return out; }
        out.status = r.statusCode;
        out.headers = r.responseHeaders;
        out.setCookies = r.setCookieHeaders;
        out.body = onData ? nil : r.responseBody;
        NSString *loc = out.headers[@"location"];
        if (out.status >= 300 && out.status < 400 && out.status != 304 && loc.length) {
            NSURL *next = [[NSURL URLWithString:loc relativeToURL:url] absoluteURL];
            if (next.host.length) {
                BOOL toGet = out.status == 303 || ((out.status == 301 || out.status == 302) && ![m isEqualToString:@"GET"]);
                if (toGet) { m = @"GET"; b = nil; }
                if (![next.host isEqualToString:url.host]) {
                    NSMutableDictionary *t = [NSMutableDictionary dictionary];
                    for (NSString *k in h) { if (![[k lowercaseString] isEqualToString:@"authorization"]) t[k] = h[k]; }
                    h = t;
                }
                url = next;
                continue;
            }
        }
        return out;
    }
    return out;
}

NKResponse *NKRequest(NSString *method, NSString *url, NSDictionary *headers, NSData *body, NSTimeInterval timeout) {
    return NKRun(method, url, headers, body, timeout, nil);
}
NKResponse *NKGet(NSString *url, NSDictionary *headers) { return NKRun(@"GET", url, headers, nil, 30, nil); }
NKResponse *NKStream(NSString *url, NSDictionary *headers, void (^onData)(NSData *chunk)) {
    return NKRun(@"GET", url, headers, nil, 60, onData);
}
NKResponse *NKPostForm(NSString *url, NSDictionary *headers, NSDictionary *fields) {
    NSMutableDictionary *h = [NSMutableDictionary dictionaryWithDictionary:headers ?: @{}];
    h[@"Content-Type"] = @"application/x-www-form-urlencoded";
    return NKRun(@"POST", url, h, [NKFormEncode(fields) dataUsingEncoding:NSUTF8StringEncoding], 30, nil);
}
NKResponse *NKPostJSON(NSString *url, NSDictionary *headers, id object) {
    NSMutableDictionary *h = [NSMutableDictionary dictionaryWithDictionary:headers ?: @{}];
    h[@"Content-Type"] = @"application/json";
    NSData *d = object ? [NSJSONSerialization dataWithJSONObject:object options:0 error:nil] : nil;
    return NKRun(@"POST", url, h, d, 30, nil);
}

NSData *NKSyncRequest(NSURLRequest *req, id *outResp, NSError **outErr) {
    NKResponse *r = NKRun(req.HTTPMethod ?: @"GET", req.URL.absoluteString, req.allHTTPHeaderFields, req.HTTPBody,
                          req.timeoutInterval > 0 ? req.timeoutInterval : 30, nil);
    if (r.error) {
        if (outErr) *outErr = r.error;
        if (outResp) *outResp = nil;
        return nil;
    }
    if (outResp) {
        NSMutableDictionary *h = [NSMutableDictionary dictionaryWithDictionary:r.headers ?: @{}];
        if (r.setCookies.count) h[@"Set-Cookie"] = [r.setCookies componentsJoinedByString:@", "];
        *outResp = [[NSHTTPURLResponse alloc] initWithURL:r.finalURL ?: req.URL statusCode:r.status HTTPVersion:@"HTTP/1.1" headerFields:h];
    }
    return r.body ?: [NSData data];
}

void NKAsync(NKResponse *(^work)(void), void (^done)(NKResponse *r)) {
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        NKResponse *r = work();
        dispatch_async(dispatch_get_main_queue(), ^{ if (done) done(r); });
    });
}

void NKImage(NSString *url, void (^done)(UIImage *img)) {
    static NSMutableDictionary *cache;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ cache = [NSMutableDictionary dictionary]; });
    if (!url.length) { if (done) done(nil); return; }
    UIImage *hit;
    @synchronized (cache) { hit = cache[url]; }
    if (hit) { if (done) done(hit); return; }
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_LOW, 0), ^{
        NKResponse *r = NKGet(url, nil);
        UIImage *img = (r.status == 200 && r.body.length) ? [UIImage imageWithData:r.body] : nil;
        if (img) { @synchronized (cache) { if (cache.count > 120) [cache removeAllObjects]; cache[url] = img; } }
        dispatch_async(dispatch_get_main_queue(), ^{ if (done) done(img); });
    });
}

void NKSelfTestIfRequested(NSString *name, void (^tests)(void (^log)(NSString *line))) {
    NSString *flag = [NSString stringWithFormat:@"/var/mobile/nk_selftest_%@", name];
    BOOL fromEnv = (getenv("NK_SELFTEST") != NULL);
    if (!fromEnv && ![[NSFileManager defaultManager] fileExistsAtPath:flag]) return;
    NSString *logPath = [flag stringByAppendingString:@".log"];
    [[NSFileManager defaultManager] removeItemAtPath:flag error:nil];
    [@"" writeToFile:logPath atomically:YES encoding:NSUTF8StringEncoding error:nil];
    void (^runTests)(void) = ^{
        void (^log)(NSString *) = ^(NSString *line) {
            printf("%s\n", [line UTF8String]);
            fflush(stdout);
            NSFileHandle *fh = [NSFileHandle fileHandleForWritingAtPath:logPath];
            [fh seekToEndOfFile];
            [fh writeData:[[line stringByAppendingString:@"\n"] dataUsingEncoding:NSUTF8StringEncoding]];
            [fh closeFile];
        };
        log([NSString stringWithFormat:@"selftest %@ start", name]);
        tests(log);
        log(@"SELF TEST DONE");
        if (fromEnv) exit(0);
    };
    if (fromEnv) {
        __block BOOL done = NO;
        dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
            runTests();
            done = YES;
        });
        while (!done) {
            [[NSRunLoop currentRunLoop] runMode:NSDefaultRunLoopMode beforeDate:[NSDate dateWithTimeIntervalSinceNow:0.05]];
        }
        exit(0);
    } else {
        dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), runTests);
    }
}
