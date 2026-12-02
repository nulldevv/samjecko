// PCAPiOSHook.m - MobileSubstrate in-process HTTP/HTTPS request & response inspector for iOS 5-10+
// Captures NSURLConnection & NSURLSession requests (GET, POST, PUT, DELETE, headers, bodies, cookies,
// arguments, values, and status/errors) across installed apps without requiring TLS MITM certificates.

#import <Foundation/Foundation.h>
#import <CFNetwork/CFHTTPMessage.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <sys/socket.h>
#import <netinet/in.h>
#import <arpa/inet.h>
#import <sys/stat.h>
#import <sys/file.h>
#import <fcntl.h>
#import <unistd.h>
#import <dlfcn.h>
#import <pthread.h>
#include "PCSocketIO.h"

#pragma clang diagnostic error "-Wunguarded-availability"

static NSDictionary *gCachedConfig = nil;
static NSTimeInterval gLastConfigRead = 0;
static pthread_mutex_t gConfigLock = PTHREAD_MUTEX_INITIALIZER;
static NSInteger gSequence = 0;

static NSString *PCHookSpoolDir(void)
{
    // The app and both package variants use this same shared location.
    return @"/var/tmp/pcapios";
}

static void PCHookEnsureSpoolDir(void)
{
    NSString *dir = PCHookSpoolDir();
    mkdir([dir UTF8String], 01777);
    chmod([dir UTF8String], 01777);
}

static NSString *PCHookCurrentProcessIdentifier(void)
{
    NSString *bid = [[NSBundle mainBundle] bundleIdentifier];
    if (bid && [bid length] > 0) return bid;
    const char *prog = getprogname();
    if (prog && strlen(prog) > 0) {
        return [NSString stringWithUTF8String:prog];
    }
    return [[NSProcessInfo processInfo] processName] ?: @"unknown.daemon";
}

static NSString *PCHookCurrentProcessName(void)
{
    NSBundle *mb = [NSBundle mainBundle];
    NSString *displayName = [[mb infoDictionary] objectForKey:@"CFBundleDisplayName"]
                         ?: [[mb infoDictionary] objectForKey:@"CFBundleName"];
    if (displayName && [displayName length] > 0) return displayName;
    const char *prog = getprogname();
    if (prog && strlen(prog) > 0) {
        return [NSString stringWithUTF8String:prog];
    }
    return [[NSProcessInfo processInfo] processName] ?: PCHookCurrentProcessIdentifier();
}

static BOOL PCHookIsExcludedProcess(void)
{
    NSString *procId = [PCHookCurrentProcessIdentifier() lowercaseString];
    if ([procId isEqualToString:@"com.ios6.pcapios"] ||
        [procId isEqualToString:@"com.ios6.pcapios.ipa"] ||
        [procId isEqualToString:@"pcapios"] ||
        [procId isEqualToString:@"com.apple.springboard"]) {
        return YES;
    }
    const char *prog = getprogname();
    if (prog) {
        if (strcmp(prog, "launchd") == 0 ||
            strcmp(prog, "syslogd") == 0 ||
            strcmp(prog, "sandboxd") == 0 ||
            strcmp(prog, "notifyd") == 0 ||
            strcmp(prog, "gssc") == 0 ||
            strcmp(prog, "mDNSResponder") == 0 ||
            strcmp(prog, "backboardd") == 0) {
            return YES;
        }
    }
    return NO;
}

static NSDictionary *PCHookConfig(void)
{
    pthread_mutex_lock(&gConfigLock);
    NSTimeInterval now = [[NSDate date] timeIntervalSince1970];
    if (!gCachedConfig || now < gLastConfigRead || (now - gLastConfigRead) >= 2.0) {
        gLastConfigRead = now;
        NSString *path = [PCHookSpoolDir() stringByAppendingPathComponent:@"config.plist"];
        NSDictionary *dict = [NSDictionary dictionaryWithContentsOfFile:path];
        if ([dict isKindOfClass:[NSDictionary class]]) {
            gCachedConfig = dict;
        } else if (!gCachedConfig) {
            gCachedConfig = [NSDictionary dictionaryWithObjectsAndKeys:
                             [NSNumber numberWithBool:YES], @"captureEnabled",
                             [NSNumber numberWithBool:YES], @"hookEnabled",
                             [NSNumber numberWithBool:YES], @"captureBodies",
                             [NSNumber numberWithInteger:28765], @"collectorPort",
                             nil];
        }
    }
    NSDictionary *config = gCachedConfig;
    pthread_mutex_unlock(&gConfigLock);
    return config;
}

static BOOL PCHookShouldCaptureCurrentApp(void)
{
    if (PCHookIsExcludedProcess()) return NO;

    NSDictionary *cfg = PCHookConfig();
    id capObj = [cfg objectForKey:@"captureEnabled"];
    if (capObj && ![capObj boolValue]) return NO;
    id hookObj = [cfg objectForKey:@"hookEnabled"];
    if (hookObj && ![hookObj boolValue]) return NO;

    NSString *filter = [cfg objectForKey:@"filterBundleId"];
    if ([filter isKindOfClass:[NSString class]] && [filter length] > 0) {
        NSString *procId = PCHookCurrentProcessIdentifier();
        NSString *procName = PCHookCurrentProcessName();
        if (![filter isEqualToString:procId] && ![filter isEqualToString:procName]) {
            return NO;
        }
    }
    return YES;
}

static NSString *PCHookBase64Encode(NSData *data)
{
    if (!data || [data length] == 0) return @"";
    static const char kTable[] = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
    const uint8_t *bytes = (const uint8_t *)[data bytes];
    NSUInteger len = [data length];
    if (len > 49152) len = 49152; // Cap body capture at 48 KB per message
    NSUInteger outCap = ((len + 2) / 3) * 4;
    char *outBuf = (char *)malloc(outCap + 1);
    if (!outBuf) return @"";

    NSUInteger i = 0, j = 0;
    while (i < len) {
        uint32_t a = i < len ? bytes[i++] : 0;
        uint32_t b = i < len ? bytes[i++] : 0;
        uint32_t c = i < len ? bytes[i++] : 0;
        uint32_t triple = (a << 16) | (b << 8) | c;
        outBuf[j++] = kTable[(triple >> 18) & 0x3F];
        outBuf[j++] = kTable[(triple >> 12) & 0x3F];
        outBuf[j++] = (i > len + 1) ? '=' : kTable[(triple >> 6) & 0x3F];
        outBuf[j++] = (i > len)     ? '=' : kTable[triple & 0x3F];
    }
    NSUInteger mod = len % 3;
    if (mod == 1 && j >= 2) {
        outBuf[j - 1] = '=';
        outBuf[j - 2] = '=';
    } else if (mod == 2 && j >= 1) {
        outBuf[j - 1] = '=';
    }
    outBuf[j] = '\0';
    NSString *res = [NSString stringWithUTF8String:outBuf];
    free(outBuf);
    return res ?: @"";
}

static NSString *PCHookNewRecordId(void)
{
    NSInteger seq = __sync_add_and_fetch(&gSequence, 1);
    return [NSString stringWithFormat:@"hook-%d-%lld-%ld",
            (int)getpid(),
            (long long)([[NSDate date] timeIntervalSince1970] * 1000.0),
            (long)seq];
}

static NSDictionary *PCHookSanitizeHeaders(NSDictionary *headers)
{
    if (![headers isKindOfClass:[NSDictionary class]]) return [NSDictionary dictionary];
    NSMutableDictionary *clean = [NSMutableDictionary dictionaryWithCapacity:[headers count]];
    for (id k in headers) {
        id v = [headers objectForKey:k];
        [clean setObject:[v description] forKey:[k description]];
    }
    return clean;
}

static NSURLRequest *PCHookApplyRewriteIfNeeded(NSURLRequest *request)
{
    if (!request || ![request URL]) return request;
    NSDictionary *cfg = PCHookConfig();
    NSDictionary *rules = [cfg objectForKey:@"hostRewriteRules"];
    if (![rules isKindOfClass:[NSDictionary class]] || [rules count] == 0) return request;

    NSString *host = [[[request URL] host] lowercaseString];
    if (!host || [host length] == 0) return request;

    NSString *target = [rules objectForKey:host];
    if (![target isKindOfClass:[NSString class]] || [target length] == 0) return request;

    NSString *abs = [[request URL] absoluteString];
    NSRange hostRange = [abs rangeOfString:[[request URL] host] options:NSCaseInsensitiveSearch];
    if (hostRange.location == NSNotFound) return request;

    NSString *rewrittenURLString = [abs stringByReplacingCharactersInRange:hostRange withString:target];
    NSURL *newURL = [NSURL URLWithString:rewrittenURLString];
    if (!newURL) return request;

    NSMutableURLRequest *mut = [request mutableCopy];
    [mut setURL:newURL];
    [mut setValue:host forHTTPHeaderField:@"X-PCAPiOS-Original-Host"];
    return mut;
}

static void PCHookEmitEvent(NSDictionary *event)
{
    if (!event) return;
    NSError *err = nil;
    NSData *json = [NSJSONSerialization dataWithJSONObject:event options:0 error:&err];
    if (!json || [json length] == 0) return;

    NSDictionary *cfg = PCHookConfig();
    NSInteger port = [[cfg objectForKey:@"collectorPort"] integerValue];
    if (port <= 0 || port > 65535) port = 28765;

    // 1. Send over loopback UDP (fast, non-blocking)
    // If the process sandbox denies network-outbound (e.g. syncdefaultsd), remember and suppress future attempts
    static BOOL gUDPDenied = NO;
    if (!gUDPDenied && [json length] <= 60000) {
        int fd = socket(AF_INET, SOCK_DGRAM, 0);
        if (fd >= 0) {
            struct sockaddr_in addr;
            memset(&addr, 0, sizeof(addr));
            addr.sin_family = AF_INET;
            addr.sin_port = htons((uint16_t)port);
            addr.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
            ssize_t sent = sendto(fd, [json bytes], [json length], MSG_DONTWAIT, (struct sockaddr *)&addr, sizeof(addr));
            if (sent < 0 && (errno == EPERM || errno == EACCES)) {
                gUDPDenied = YES;
            }
            close(fd);
        }
    }
    // A captured 48 KiB body already exceeds the UDP limit after Base64.
    // Use the existing loopback TCP collector rather than silently losing
    // large records in apps whose sandbox cannot write the shared spool.
    if (!gUDPDenied && [json length] > 60000 && [json length] <= PC_CAPTURE_MAX_BYTES) {
        PCSendCaptureTCP([json bytes], [json length], (uint16_t)port, 250);
    }

    // 2. Append to shared spool file (/var/tmp/pcapios/events.jsonl) with 0666 permissions for all users
    PCHookEnsureSpoolDir();
    NSString *spoolFile = [PCHookSpoolDir() stringByAppendingPathComponent:@"events.jsonl"];
    int f = open([spoolFile UTF8String], O_WRONLY | O_CREAT | O_APPEND | O_NOFOLLOW, 0666);
    if (f >= 0) {
        fchmod(f, 0666);
        if (flock(f, LOCK_EX) == 0) {
            NSMutableData *line = [json mutableCopy];
            [line appendBytes:"\n" length:1];
            off_t start = lseek(f, 0, SEEK_END);
            if (start >= 0 && write(f, [line bytes], [line length]) != (ssize_t)[line length]) {
                ftruncate(f, start);
            }
        }
        close(f);
    }
}

static NSMutableDictionary *PCHookBaseEventForRequest(NSURLRequest *req, NSString *recordId, NSTimeInterval startTime)
{
    NSMutableDictionary *ev = [NSMutableDictionary dictionary];
    [ev setObject:(recordId ?: PCHookNewRecordId()) forKey:@"recordId"];
    [ev setObject:[NSNumber numberWithDouble:startTime] forKey:@"timestamp"];

    NSString *bundleId = PCHookCurrentProcessIdentifier();
    NSString *appName = PCHookCurrentProcessName();
    [ev setObject:bundleId forKey:@"appBundleId"];
    [ev setObject:appName forKey:@"appName"];
    [ev setObject:[NSNumber numberWithInt:(int)getpid()] forKey:@"pid"];
    [ev setObject:@"Substrate Hook" forKey:@"captureSource"];

    NSString *method = [req HTTPMethod] ?: @"GET";
    NSString *urlStr = [[req URL] absoluteString] ?: @"";
    [ev setObject:method forKey:@"method"];
    [ev setObject:urlStr forKey:@"url"];

    NSMutableDictionary *headers = [NSMutableDictionary dictionaryWithDictionary:PCHookSanitizeHeaders([req allHTTPHeaderFields])];
    // Include cookies from NSHTTPCookieStorage if not explicitly set on the request
    if ([req HTTPShouldHandleCookies] && [req URL] && ![headers objectForKey:@"Cookie"] && ![headers objectForKey:@"cookie"]) {
        NSArray *cookies = [[NSHTTPCookieStorage sharedHTTPCookieStorage] cookiesForURL:[req URL]];
        if ([cookies count] > 0) {
            NSDictionary *cookieFields = [NSHTTPCookie requestHeaderFieldsWithCookies:cookies];
            NSString *cookieStr = [cookieFields objectForKey:@"Cookie"];
            if ([cookieStr length] > 0) {
                [headers setObject:cookieStr forKey:@"Cookie"];
            }
        }
    }
    [ev setObject:headers forKey:@"requestHeaders"];

    NSDictionary *cfg = PCHookConfig();
    BOOL captureBodies = [cfg objectForKey:@"captureBodies"] ? [[cfg objectForKey:@"captureBodies"] boolValue] : YES;
    NSData *body = [req HTTPBody];
    if (body && [body length] > 0) {
        [ev setObject:[NSNumber numberWithLongLong:(long long)[body length]] forKey:@"bytesSent"];
        if (captureBodies) {
            [ev setObject:PCHookBase64Encode(body) forKey:@"requestBodyBase64"];
        }
    } else {
        [ev setObject:[NSNumber numberWithLongLong:0] forKey:@"bytesSent"];
    }

    if ([[[req URL] scheme] caseInsensitiveCompare:@"https"] == NSOrderedSame) {
        [ev setObject:([[req URL] host] ?: @"") forKey:@"tlsSNI"];
        [ev setObject:@"System TLS (Hook)" forKey:@"tlsVersion"];
    }

    return ev;
}

static void PCHookPopulateResponseIntoEvent(NSMutableDictionary *ev,
                                            NSURLResponse *resp,
                                            NSData *respData,
                                            NSError *error,
                                            NSTimeInterval startTime)
{
    NSTimeInterval now = [[NSDate date] timeIntervalSince1970];
    NSInteger dur = (NSInteger)((now - startTime) * 1000.0);
    if (dur < 0) dur = 0;
    [ev setObject:[NSNumber numberWithInteger:dur] forKey:@"durationMs"];

    if ([resp isKindOfClass:[NSHTTPURLResponse class]]) {
        NSHTTPURLResponse *http = (NSHTTPURLResponse *)resp;
        [ev setObject:[NSNumber numberWithInteger:[http statusCode]] forKey:@"statusCode"];
        [ev setObject:PCHookSanitizeHeaders([http allHeaderFields]) forKey:@"responseHeaders"];
    }
    if ([resp MIMEType]) {
        [ev setObject:[resp MIMEType] forKey:@"mimeType"];
    }

    if (respData && [respData length] > 0) {
        [ev setObject:[NSNumber numberWithLongLong:(long long)[respData length]] forKey:@"bytesReceived"];
        NSDictionary *cfg = PCHookConfig();
        BOOL captureBodies = [cfg objectForKey:@"captureBodies"] ? [[cfg objectForKey:@"captureBodies"] boolValue] : YES;
        if (captureBodies) {
            [ev setObject:PCHookBase64Encode(respData) forKey:@"responseBodyBase64"];
        }
    }

    if (error) {
        NSString *errDesc = [NSString stringWithFormat:@"[%ld] %@",
                             (long)[error code],
                             [error localizedDescription] ?: [error domain]];
        [ev setObject:errDesc forKey:@"errorText"];
    }
}

// ============================================================================
// NSURLConnection Delegate Proxy
// ============================================================================

@interface PCHOOKConnectionProxy : NSObject
@property (nonatomic, strong) id targetDelegate;
@property (nonatomic, strong) NSURLRequest *capturedRequest;
@property (nonatomic, strong) NSURLResponse *capturedResponse;
@property (nonatomic, strong) NSMutableData *capturedData;
@property (nonatomic, copy) NSString *recordId;
@property (nonatomic) NSTimeInterval startTime;
@property (nonatomic) BOOL didFinish;
@property (nonatomic) long long receivedBytes;
@end

@implementation PCHOOKConnectionProxy

- (instancetype)initWithDelegate:(id)delegate request:(NSURLRequest *)request
{
    self = [super init];
    if (self) {
        _targetDelegate = delegate;
        _capturedRequest = request;
        _capturedData = [[NSMutableData alloc] init];
        _recordId = PCHookNewRecordId();
        _startTime = [[NSDate date] timeIntervalSince1970];

        if (PCHookShouldCaptureCurrentApp()) {
            NSMutableDictionary *ev = PCHookBaseEventForRequest(request, _recordId, _startTime);
            dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_LOW, 0), ^{
                PCHookEmitEvent(ev);
            });
        }
    }
    return self;
}

- (BOOL)respondsToSelector:(SEL)aSelector
{
    if ([super respondsToSelector:aSelector]) return YES;
    return [_targetDelegate respondsToSelector:aSelector];
}

- (id)forwardingTargetForSelector:(SEL)aSelector
{
    return _targetDelegate;
}

- (NSMethodSignature *)methodSignatureForSelector:(SEL)sel
{
    NSMethodSignature *sig = [super methodSignatureForSelector:sel];
    if (!sig && _targetDelegate) {
        sig = [_targetDelegate methodSignatureForSelector:sel];
    }
    return sig;
}

- (void)forwardInvocation:(NSInvocation *)invocation
{
    if ([_targetDelegate respondsToSelector:[invocation selector]]) {
        [invocation invokeWithTarget:_targetDelegate];
    }
}

- (NSURLRequest *)connection:(NSURLConnection *)connection
             willSendRequest:(NSURLRequest *)request
            redirectResponse:(NSURLResponse *)response
{
    NSURLRequest *req = PCHookApplyRewriteIfNeeded(request);
    if (req) _capturedRequest = req;
    if ([_targetDelegate respondsToSelector:@selector(connection:willSendRequest:redirectResponse:)]) {
        return [_targetDelegate connection:connection willSendRequest:req redirectResponse:response];
    }
    return req;
}

- (void)connection:(NSURLConnection *)connection didReceiveResponse:(NSURLResponse *)response
{
    _capturedResponse = response;
    [_capturedData setLength:0];
    _receivedBytes = 0;
    if ([_targetDelegate respondsToSelector:@selector(connection:didReceiveResponse:)]) {
        [_targetDelegate connection:connection didReceiveResponse:response];
    }
}

- (void)connection:(NSURLConnection *)connection didReceiveData:(NSData *)data
{
    _receivedBytes += (long long)[data length];
    if (data && [_capturedData length] < 49152) {
        NSUInteger remain = 49152 - [_capturedData length];
        NSUInteger toAppend = [data length] < remain ? [data length] : remain;
        [_capturedData appendBytes:[data bytes] length:toAppend];
    }
    if ([_targetDelegate respondsToSelector:@selector(connection:didReceiveData:)]) {
        [_targetDelegate connection:connection didReceiveData:data];
    }
}

- (void)connectionDidFinishLoading:(NSURLConnection *)connection
{
    if (!_didFinish) {
        _didFinish = YES;
        if (PCHookShouldCaptureCurrentApp()) {
            NSURLRequest *req = _capturedRequest;
            NSURLResponse *resp = _capturedResponse;
            NSData *data = [_capturedData copy];
            long long receivedBytes = _receivedBytes;
            NSString *rid = _recordId;
            NSTimeInterval st = _startTime;
            dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_LOW, 0), ^{
                NSMutableDictionary *ev = PCHookBaseEventForRequest(req, rid, st);
                PCHookPopulateResponseIntoEvent(ev, resp, data, nil, st);
                [ev setObject:@(receivedBytes) forKey:@"bytesReceived"];
                PCHookEmitEvent(ev);
            });
        }
    }
    if ([_targetDelegate respondsToSelector:@selector(connectionDidFinishLoading:)]) {
        [_targetDelegate connectionDidFinishLoading:connection];
    }
}

- (void)connection:(NSURLConnection *)connection didFailWithError:(NSError *)error
{
    if (!_didFinish) {
        _didFinish = YES;
        if (PCHookShouldCaptureCurrentApp()) {
            NSURLRequest *req = _capturedRequest;
            NSURLResponse *resp = _capturedResponse;
            NSData *data = [_capturedData copy];
            long long receivedBytes = _receivedBytes;
            NSString *rid = _recordId;
            NSTimeInterval st = _startTime;
            dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_LOW, 0), ^{
                NSMutableDictionary *ev = PCHookBaseEventForRequest(req, rid, st);
                PCHookPopulateResponseIntoEvent(ev, resp, data, error, st);
                [ev setObject:@(receivedBytes) forKey:@"bytesReceived"];
                PCHookEmitEvent(ev);
            });
        }
    }
    if ([_targetDelegate respondsToSelector:@selector(connection:didFailWithError:)]) {
        [_targetDelegate connection:connection didFailWithError:error];
    }
}

@end

// ============================================================================
// Method Swizzling Implementations
// ============================================================================

static IMP gOrigSendSync = NULL;
static IMP gOrigSendAsync = NULL;
static IMP gOrigInitDelegateStart = NULL;
static IMP gOrigInitDelegate = NULL;
static IMP gOrigConnWithRequest = NULL;
static IMP gOrigSessionDataReq = NULL;
static IMP gOrigSessionDataURL = NULL;
static IMP gOrigSessionDataReqNoHandler = NULL;
static IMP gOrigSessionDataURLNoHandler = NULL;

static NSData *PCHook_sendSynchronousRequest(id self, SEL _cmd, NSURLRequest *request, NSURLResponse **response, NSError **error)
{
    NSURLRequest *effectiveReq = PCHookApplyRewriteIfNeeded(request);
    BOOL capture = PCHookShouldCaptureCurrentApp();
    NSString *recordId = nil;
    NSTimeInterval startTime = [[NSDate date] timeIntervalSince1970];

    if (capture) {
        recordId = PCHookNewRecordId();
        NSMutableDictionary *startEv = PCHookBaseEventForRequest(effectiveReq, recordId, startTime);
        PCHookEmitEvent(startEv);
    }

    NSURLResponse *localResp = nil;
    NSError *localErr = nil;
    typedef NSData *(*SendSyncFunc)(id, SEL, NSURLRequest *, NSURLResponse **, NSError **);
    NSData *data = ((SendSyncFunc)gOrigSendSync)(self, _cmd, effectiveReq, &localResp, &localErr);

    if (response) *response = localResp;
    if (error) *error = localErr;

    if (capture) {
        NSMutableDictionary *ev = PCHookBaseEventForRequest(effectiveReq, recordId, startTime);
        PCHookPopulateResponseIntoEvent(ev, localResp, data, localErr, startTime);
        PCHookEmitEvent(ev);
    }

    return data;
}

static void PCHook_sendAsynchronousRequest(id self, SEL _cmd, NSURLRequest *request, NSOperationQueue *queue,
                                           void (^handler)(NSURLResponse *, NSData *, NSError *))
{
    NSURLRequest *effectiveReq = PCHookApplyRewriteIfNeeded(request);
    BOOL capture = PCHookShouldCaptureCurrentApp();
    NSString *recordId = capture ? PCHookNewRecordId() : nil;
    NSTimeInterval startTime = [[NSDate date] timeIntervalSince1970];

    if (capture) {
        NSMutableDictionary *startEv = PCHookBaseEventForRequest(effectiveReq, recordId, startTime);
        dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_LOW, 0), ^{
            PCHookEmitEvent(startEv);
        });
    }

    void (^wrappedHandler)(NSURLResponse *, NSData *, NSError *) = ^(NSURLResponse *resp, NSData *data, NSError *err) {
        if (capture) {
            dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_LOW, 0), ^{
                NSMutableDictionary *ev = PCHookBaseEventForRequest(effectiveReq, recordId, startTime);
                PCHookPopulateResponseIntoEvent(ev, resp, data, err, startTime);
                PCHookEmitEvent(ev);
            });
        }
        if (handler) handler(resp, data, err);
    };

    typedef void (*SendAsyncFunc)(id, SEL, NSURLRequest *, NSOperationQueue *, void (^)(NSURLResponse *, NSData *, NSError *));
    ((SendAsyncFunc)gOrigSendAsync)(self, _cmd, effectiveReq, queue, wrappedHandler);
}

static id PCHook_initWithRequestDelegateStart(id self, SEL _cmd, NSURLRequest *request, id delegate, BOOL startImmediately)
{
    NSURLRequest *effectiveReq = PCHookApplyRewriteIfNeeded(request);
    id proxyDelegate = delegate;
    if (![delegate isKindOfClass:[PCHOOKConnectionProxy class]] && PCHookShouldCaptureCurrentApp()) {
        proxyDelegate = [[PCHOOKConnectionProxy alloc] initWithDelegate:delegate request:effectiveReq];
    }
    typedef id (*InitFunc)(id, SEL, NSURLRequest *, id, BOOL);
    return ((InitFunc)gOrigInitDelegateStart)(self, _cmd, effectiveReq, proxyDelegate, startImmediately);
}

static id PCHook_initWithRequestDelegate(id self, SEL _cmd, NSURLRequest *request, id delegate)
{
    NSURLRequest *effectiveReq = PCHookApplyRewriteIfNeeded(request);
    id proxyDelegate = delegate;
    if (![delegate isKindOfClass:[PCHOOKConnectionProxy class]] && PCHookShouldCaptureCurrentApp()) {
        proxyDelegate = [[PCHOOKConnectionProxy alloc] initWithDelegate:delegate request:effectiveReq];
    }
    typedef id (*InitFunc)(id, SEL, NSURLRequest *, id);
    return ((InitFunc)gOrigInitDelegate)(self, _cmd, effectiveReq, proxyDelegate);
}

static id PCHook_connectionWithRequest(id self, SEL _cmd, NSURLRequest *request, id delegate)
{
    NSURLRequest *effectiveReq = PCHookApplyRewriteIfNeeded(request);
    id proxyDelegate = delegate;
    if (![delegate isKindOfClass:[PCHOOKConnectionProxy class]] && PCHookShouldCaptureCurrentApp()) {
        proxyDelegate = [[PCHOOKConnectionProxy alloc] initWithDelegate:delegate request:effectiveReq];
    }
    typedef id (*ConnFunc)(id, SEL, NSURLRequest *, id);
    return ((ConnFunc)gOrigConnWithRequest)(self, _cmd, effectiveReq, proxyDelegate);
}

// NSURLSession hooks (iOS 7.0+)
static id PCHook_sessionDataTaskWithRequest(id self, SEL _cmd, NSURLRequest *request,
                                            void (^completionHandler)(NSData *, NSURLResponse *, NSError *))
{
    NSURLRequest *effectiveReq = PCHookApplyRewriteIfNeeded(request);
    if (!completionHandler || !PCHookShouldCaptureCurrentApp()) {
        typedef id (*Func)(id, SEL, NSURLRequest *, void (^)(NSData *, NSURLResponse *, NSError *));
        return ((Func)gOrigSessionDataReq)(self, _cmd, effectiveReq, completionHandler);
    }

    NSString *recordId = PCHookNewRecordId();
    NSTimeInterval startTime = [[NSDate date] timeIntervalSince1970];
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_LOW, 0), ^{
        NSMutableDictionary *startEv = PCHookBaseEventForRequest(effectiveReq, recordId, startTime);
        [startEv setObject:@"NSURLSession Hook" forKey:@"captureSource"];
        PCHookEmitEvent(startEv);
    });

    void (^wrapped)(NSData *, NSURLResponse *, NSError *) = ^(NSData *data, NSURLResponse *resp, NSError *err) {
        dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_LOW, 0), ^{
            NSMutableDictionary *ev = PCHookBaseEventForRequest(effectiveReq, recordId, startTime);
            [ev setObject:@"NSURLSession Hook" forKey:@"captureSource"];
            PCHookPopulateResponseIntoEvent(ev, resp, data, err, startTime);
            PCHookEmitEvent(ev);
        });
        completionHandler(data, resp, err);
    };

    typedef id (*Func)(id, SEL, NSURLRequest *, void (^)(NSData *, NSURLResponse *, NSError *));
    return ((Func)gOrigSessionDataReq)(self, _cmd, effectiveReq, wrapped);
}

static id PCHook_sessionDataTaskWithURL(id self, SEL _cmd, NSURL *url,
                                        void (^completionHandler)(NSData *, NSURLResponse *, NSError *))
{
    NSURLRequest *req = url ? [NSURLRequest requestWithURL:url] : nil;
    NSURLRequest *effectiveReq = PCHookApplyRewriteIfNeeded(req);
    NSURL *effectiveURL = [effectiveReq URL] ?: url;

    if (!completionHandler || !PCHookShouldCaptureCurrentApp() || !effectiveReq) {
        typedef id (*Func)(id, SEL, NSURL *, void (^)(NSData *, NSURLResponse *, NSError *));
        return ((Func)gOrigSessionDataURL)(self, _cmd, effectiveURL, completionHandler);
    }

    NSString *recordId = PCHookNewRecordId();
    NSTimeInterval startTime = [[NSDate date] timeIntervalSince1970];
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_LOW, 0), ^{
        NSMutableDictionary *startEv = PCHookBaseEventForRequest(effectiveReq, recordId, startTime);
        [startEv setObject:@"NSURLSession Hook" forKey:@"captureSource"];
        PCHookEmitEvent(startEv);
    });

    void (^wrapped)(NSData *, NSURLResponse *, NSError *) = ^(NSData *data, NSURLResponse *resp, NSError *err) {
        dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_LOW, 0), ^{
            NSMutableDictionary *ev = PCHookBaseEventForRequest(effectiveReq, recordId, startTime);
            [ev setObject:@"NSURLSession Hook" forKey:@"captureSource"];
            PCHookPopulateResponseIntoEvent(ev, resp, data, err, startTime);
            PCHookEmitEvent(ev);
        });
        completionHandler(data, resp, err);
    };

    typedef id (*Func)(id, SEL, NSURL *, void (^)(NSData *, NSURLResponse *, NSError *));
    return ((Func)gOrigSessionDataURL)(self, _cmd, effectiveURL, wrapped);
}

static id PCHook_sessionDataTaskWithRequestNoHandler(id self, SEL _cmd, NSURLRequest *request)
{
    NSURLRequest *effectiveReq = PCHookApplyRewriteIfNeeded(request);
    if (PCHookShouldCaptureCurrentApp() && effectiveReq) {
        NSString *recordId = PCHookNewRecordId();
        NSTimeInterval startTime = [[NSDate date] timeIntervalSince1970];
        dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_LOW, 0), ^{
            NSMutableDictionary *startEv = PCHookBaseEventForRequest(effectiveReq, recordId, startTime);
            [startEv setObject:@"NSURLSession Hook" forKey:@"captureSource"];
            PCHookEmitEvent(startEv);
        });
    }
    typedef id (*Func)(id, SEL, NSURLRequest *);
    return ((Func)gOrigSessionDataReqNoHandler)(self, _cmd, effectiveReq);
}

static id PCHook_sessionDataTaskWithURLNoHandler(id self, SEL _cmd, NSURL *url)
{
    NSURLRequest *req = url ? [NSURLRequest requestWithURL:url] : nil;
    NSURLRequest *effectiveReq = PCHookApplyRewriteIfNeeded(req);
    NSURL *effectiveURL = [effectiveReq URL] ?: url;
    if (PCHookShouldCaptureCurrentApp() && effectiveReq) {
        NSString *recordId = PCHookNewRecordId();
        NSTimeInterval startTime = [[NSDate date] timeIntervalSince1970];
        dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_LOW, 0), ^{
            NSMutableDictionary *startEv = PCHookBaseEventForRequest(effectiveReq, recordId, startTime);
            [startEv setObject:@"NSURLSession Hook" forKey:@"captureSource"];
            PCHookEmitEvent(startEv);
        });
    }
    typedef id (*Func)(id, SEL, NSURL *);
    return ((Func)gOrigSessionDataURLNoHandler)(self, _cmd, effectiveURL);
}

#if defined(__arm__)
// Legacy WebKit creates CFURLConnection objects directly, bypassing the
// Objective-C loading methods above. Only inspect calls made by WebKit so
// Foundation loads aren't reported twice.
typedef const void *(*PCCreateCFConnection)(CFAllocatorRef, const void *, const void *, CFDictionaryRef);
static PCCreateCFConnection gOriginalCFCreate;
static CFURLRef (*gCFRequestURL)(const void *);
static CFStringRef (*gCFRequestCopyMethod)(const void *);
static CFDictionaryRef (*gCFRequestCopyHeaders)(const void *);
static CFDataRef (*gCFRequestCopyBody)(const void *);
static CFReadStreamRef (*gOriginalHTTPStream)(CFAllocatorRef, CFHTTPMessageRef);
static CFReadStreamRef (*gOriginalStreamedHTTP)(CFAllocatorRef, CFHTTPMessageRef, CFReadStreamRef);
static CFURLRef (*gHTTPMessageCopyURL)(CFHTTPMessageRef);
static CFStringRef (*gHTTPMessageCopyMethod)(CFHTTPMessageRef);
static CFDictionaryRef (*gHTTPMessageCopyHeaders)(CFHTTPMessageRef);
static CFDataRef (*gHTTPMessageCopyBody)(CFHTTPMessageRef);

static void PCCaptureHTTPStreamRequest(CFHTTPMessageRef request, void *returnAddress, BOOL streamed)
{
    Dl_info caller = {0};
    if (!request || !dladdr(returnAddress, &caller) || !caller.dli_fname ||
        strstr(caller.dli_fname, "/CFNetwork.framework/") ||
        strstr(caller.dli_fname, "/Foundation.framework/") ||
        strstr(caller.dli_fname, "/WebCore.framework/") ||
        strstr(caller.dli_fname, "/WebKit.framework/") ||
        !PCHookShouldCaptureCurrentApp()) return;

    NSURL *url = CFBridgingRelease(gHTTPMessageCopyURL(request));
    NSString *scheme = url.scheme.lowercaseString;
    if (![scheme isEqualToString:@"http"] && ![scheme isEqualToString:@"https"]) return;
    NSMutableURLRequest *copy = [NSMutableURLRequest requestWithURL:url];
    [copy setHTTPShouldHandleCookies:NO];
    NSString *method = CFBridgingRelease(gHTTPMessageCopyMethod(request));
    if (method.length) [copy setHTTPMethod:method];
    [copy setAllHTTPHeaderFields:CFBridgingRelease(gHTTPMessageCopyHeaders(request))];
    // A streamed upload body belongs to the application. Never read its stream.
    if (!streamed) [copy setHTTPBody:CFBridgingRelease(gHTTPMessageCopyBody(request))];
    NSMutableDictionary *event = PCHookBaseEventForRequest(copy, nil, [[NSDate date] timeIntervalSince1970]);
    [event setObject:@"CFNetwork HTTP Stream" forKey:@"captureSource"];
    PCHookEmitEvent(event);
}

static CFReadStreamRef PCHookCreateHTTPStream(CFAllocatorRef allocator, CFHTTPMessageRef request)
{
    CFReadStreamRef stream = gOriginalHTTPStream(allocator, request);
    if (stream) {
        @autoreleasepool {
            PCCaptureHTTPStreamRequest(request, __builtin_extract_return_addr(__builtin_return_address(0)), NO);
        }
    }
    return stream;
}

static CFReadStreamRef PCHookCreateStreamedHTTP(CFAllocatorRef allocator, CFHTTPMessageRef request, CFReadStreamRef body)
{
    CFReadStreamRef stream = gOriginalStreamedHTTP(allocator, request, body);
    if (stream) {
        @autoreleasepool {
            PCCaptureHTTPStreamRequest(request, __builtin_extract_return_addr(__builtin_return_address(0)), YES);
        }
    }
    return stream;
}

static const void *PCCaptureCFConnection(CFAllocatorRef allocator, const void *request,
                                         const void *client, CFDictionaryRef properties)
{
    const void *connection = gOriginalCFCreate(allocator, request, client, properties);
    Dl_info caller = {0};
    if (!connection || !request ||
        !dladdr(__builtin_extract_return_addr(__builtin_return_address(0)), &caller) ||
        !caller.dli_fname ||
        (!strstr(caller.dli_fname, "/WebCore.framework/") &&
         !strstr(caller.dli_fname, "/WebKit.framework/")) ||
        !PCHookShouldCaptureCurrentApp()) return connection;

    NSURL *url = (__bridge NSURL *)gCFRequestURL(request);
    NSString *scheme = [[url scheme] lowercaseString];
    if (![scheme isEqualToString:@"http"] && ![scheme isEqualToString:@"https"]) return connection;

    NSMutableURLRequest *copy = [NSMutableURLRequest requestWithURL:url];
    // The request may use a WebKit-specific cookie store. Use its actual headers.
    [copy setHTTPShouldHandleCookies:NO];
    NSString *method = gCFRequestCopyMethod ? CFBridgingRelease(gCFRequestCopyMethod(request)) : nil;
    if (method.length) [copy setHTTPMethod:method];
    if (gCFRequestCopyHeaders) [copy setAllHTTPHeaderFields:CFBridgingRelease(gCFRequestCopyHeaders(request))];
    if (gCFRequestCopyBody) [copy setHTTPBody:CFBridgingRelease(gCFRequestCopyBody(request))];
    NSMutableDictionary *event = PCHookBaseEventForRequest(copy, nil, [[NSDate date] timeIntervalSince1970]);
    [event setObject:@"WebKit CFNetwork" forKey:@"captureSource"];
    PCHookEmitEvent(event);
    return connection;
}

static void PCInstallCFNetworkCapture(void)
{
    void *network = dlopen("/System/Library/Frameworks/CFNetwork.framework/CFNetwork", RTLD_LAZY | RTLD_LOCAL);
    if (!network) return;
    void (*hook)(void *, void *, void **) = dlsym(RTLD_DEFAULT, "MSHookFunction");
    if (!hook) return;
    gHTTPMessageCopyURL = dlsym(network, "CFHTTPMessageCopyRequestURL");
    gHTTPMessageCopyMethod = dlsym(network, "CFHTTPMessageCopyRequestMethod");
    gHTTPMessageCopyHeaders = dlsym(network, "CFHTTPMessageCopyAllHeaderFields");
    gHTTPMessageCopyBody = dlsym(network, "CFHTTPMessageCopyBody");
    if (gHTTPMessageCopyURL && gHTTPMessageCopyMethod && gHTTPMessageCopyHeaders && gHTTPMessageCopyBody) {
        void *stream = dlsym(network, "CFReadStreamCreateForHTTPRequest");
        if (stream) hook(stream, (void *)PCHookCreateHTTPStream, (void **)&gOriginalHTTPStream);
        void *streamed = dlsym(network, "CFReadStreamCreateForStreamedHTTPRequest");
        if (streamed) hook(streamed, (void *)PCHookCreateStreamedHTTP, (void **)&gOriginalStreamedHTTP);
    }
    void *create = dlsym(network, "CFURLConnectionCreateWithProperties");
    gCFRequestURL = dlsym(network, "CFURLRequestGetURL");
    if (!create || !gCFRequestURL) return;
    gCFRequestCopyMethod = dlsym(network, "CFURLRequestCopyHTTPRequestMethod");
    gCFRequestCopyHeaders = dlsym(network, "CFURLRequestCopyAllHTTPHeaderFields");
    gCFRequestCopyBody = dlsym(network, "CFURLRequestCopyHTTPRequestBody");
    hook(create, (void *)PCCaptureCFConnection, (void **)&gOriginalCFCreate);
}
#endif

__attribute__((constructor))
static void PCAPiOSHookInit(void)
{
    @autoreleasepool {
        if (PCHookIsExcludedProcess()) {
            return;
        }

#if defined(__arm__)
        NSString *bundleExtension = [[[NSBundle mainBundle] bundlePath] pathExtension];
        if ([bundleExtension isEqualToString:@"app"] || [bundleExtension isEqualToString:@"xpc"])
            PCInstallCFNetworkCapture();
#endif

        Class connClass = [NSURLConnection class];
        if (connClass) {
            Method mSync = class_getClassMethod(connClass, @selector(sendSynchronousRequest:returningResponse:error:));
            if (mSync) {
                gOrigSendSync = method_setImplementation(mSync, (IMP)PCHook_sendSynchronousRequest);
            }
            Method mAsync = class_getClassMethod(connClass, @selector(sendAsynchronousRequest:queue:completionHandler:));
            if (mAsync) {
                gOrigSendAsync = method_setImplementation(mAsync, (IMP)PCHook_sendAsynchronousRequest);
            }
            Method mInitStart = class_getInstanceMethod(connClass, @selector(initWithRequest:delegate:startImmediately:));
            if (mInitStart) {
                gOrigInitDelegateStart = method_setImplementation(mInitStart, (IMP)PCHook_initWithRequestDelegateStart);
            }
            Method mInit = class_getInstanceMethod(connClass, @selector(initWithRequest:delegate:));
            if (mInit) {
                gOrigInitDelegate = method_setImplementation(mInit, (IMP)PCHook_initWithRequestDelegate);
            }
            Method mConn = class_getClassMethod(connClass, @selector(connectionWithRequest:delegate:));
            if (mConn) {
                gOrigConnWithRequest = method_setImplementation(mConn, (IMP)PCHook_connectionWithRequest);
            }
        }

        Class sessionClass = NSClassFromString(@"NSURLSession");
        if (sessionClass) {
            Method mDataReq = class_getInstanceMethod(sessionClass, @selector(dataTaskWithRequest:completionHandler:));
            if (mDataReq) {
                gOrigSessionDataReq = method_setImplementation(mDataReq, (IMP)PCHook_sessionDataTaskWithRequest);
            }
            Method mDataURL = class_getInstanceMethod(sessionClass, @selector(dataTaskWithURL:completionHandler:));
            if (mDataURL) {
                gOrigSessionDataURL = method_setImplementation(mDataURL, (IMP)PCHook_sessionDataTaskWithURL);
            }
            Method mDataReqNo = class_getInstanceMethod(sessionClass, @selector(dataTaskWithRequest:));
            if (mDataReqNo) {
                gOrigSessionDataReqNoHandler = method_setImplementation(mDataReqNo, (IMP)PCHook_sessionDataTaskWithRequestNoHandler);
            }
            Method mDataURLNo = class_getInstanceMethod(sessionClass, @selector(dataTaskWithURL:));
            if (mDataURLNo) {
                gOrigSessionDataURLNoHandler = method_setImplementation(mDataURLNo, (IMP)PCHook_sessionDataTaskWithURLNoHandler);
            }
        }
    }
}
