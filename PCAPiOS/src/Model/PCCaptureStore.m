#import "PCCaptureStore.h"
#import "PCCommon.h"
#include "PCLineBuffer.h"
#include <errno.h>
#include <sys/stat.h>
#include <sys/file.h>
#include <fcntl.h>
#include <unistd.h>

static const NSUInteger kMaxStoredRecords = 800;
static const NSUInteger kSpoolReadSize = 512 * 1024;
static const unsigned long long kSpoolStartupWindow = 2 * 1024 * 1024;

@interface PCCaptureStore ()
- (void)ingestJSONDictionaryInternal:(NSDictionary *)dict notify:(BOOL)notify;
@end

typedef struct { void *store; BOOL changed; } PCSpoolReadContext;
static void PCIngestSpoolLine(const void *bytes, size_t length, void *opaque)
{
    PCSpoolReadContext *context = opaque;
    NSData *line = [NSData dataWithBytes:bytes length:length];
    id dict = [NSJSONSerialization JSONObjectWithData:line options:0 error:NULL];
    if ([dict isKindOfClass:[NSDictionary class]]) {
        [(__bridge PCCaptureStore *)context->store ingestJSONDictionaryInternal:dict notify:NO];
        context->changed = YES;
    }
}

// The hook takes the same lock while appending. Leave any records written
// since the reader took its snapshot for the next read.
static BOOL PCTruncateSpool(NSString *path, off_t expectedSize)
{
    int fd = open([path fileSystemRepresentation], O_WRONLY | O_NOFOLLOW);
    if (fd < 0) return NO;
    struct stat info;
    BOOL truncated = flock(fd, LOCK_EX) == 0 &&
        (expectedSize < 0 || (fstat(fd, &info) == 0 && info.st_size == expectedSize)) &&
        ftruncate(fd, 0) == 0;
    close(fd);
    return truncated;
}

@implementation PCCaptureStore {
    NSMutableArray *_records;
    NSMutableDictionary *_byId;
    unsigned long long _spoolOffset;
    PCLineBuffer _spoolLines;
    ino_t _spoolInode;
    dev_t _spoolDevice;
}

+ (instancetype)sharedStore
{
    static PCCaptureStore *shared = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        shared = [[PCCaptureStore alloc] init];
    });
    return shared;
}

- (instancetype)init
{
    self = [super init];
    if (self) {
        _records = [NSMutableArray array];
        _byId = [NSMutableDictionary dictionary];
        _spoolOffset = 0;
        _spoolLines.limit = (size_t)kSpoolStartupWindow;
    }
    return self;
}

- (void)dealloc
{
    PCLineBufferReset(&_spoolLines, 0);
}

- (NSString *)historyFilePath
{
    NSArray *paths = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES);
    NSString *dir = [paths firstObject] ?: PCSpoolDirectory();
    [[NSFileManager defaultManager] createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:NULL];
    return [dir stringByAppendingPathComponent:@"captured_requests.json"];
}

- (void)loadFromDisk
{
    NSString *path = [self historyFilePath];
    NSData *data = [NSData dataWithContentsOfFile:path];
    if (data.length) {
        NSArray *arr = [NSJSONSerialization JSONObjectWithData:data options:0 error:NULL];
        if ([arr isKindOfClass:[NSArray class]]) {
            @synchronized (self) {
                [_records removeAllObjects];
                [_byId removeAllObjects];
                for (NSDictionary *d in arr) {
                    PCRequestRecord *r = [PCRequestRecord fromDictionary:d];
                    if (r && r.recordId.length) {
                        [_records addObject:r];
                        _byId[r.recordId] = r;
                    }
                }
            }
        }
    }
    [self ingestSpoolFile];
    PCMain(^{
        [[NSNotificationCenter defaultCenter] postNotificationName:PCCaptureStoreDidChangeNotification object:self];
    });
}

- (void)saveToDisk
{
    NSArray *snapshot = nil;
    @synchronized (self) {
        snapshot = [_records copy];
    }
    NSMutableArray *out = [NSMutableArray arrayWithCapacity:MIN((NSUInteger)300, snapshot.count)];
    for (NSUInteger i = 0; i < snapshot.count && i < 300; i++) {
        PCRequestRecord *r = snapshot[i];
        [out addObject:[r toDictionary]];
    }
    NSData *json = [NSJSONSerialization dataWithJSONObject:out options:0 error:NULL];
    if (json.length) {
        NSString *path = [self historyFilePath];
        [json writeToFile:path atomically:YES];
        PCExcludeFromBackup(path);
    }
}

- (void)ingestSpoolFile
{
    BOOL changed;
    @synchronized (self) { changed = [self readSpoolFile]; }
    if (changed) PCMain(^{
        [[NSNotificationCenter defaultCenter] postNotificationName:PCCaptureStoreDidChangeNotification object:self];
    });
}

- (BOOL)readSpoolFile
{
    NSString *spoolPath = PCSpoolEventsFilePath();
    int fd = open([spoolPath fileSystemRepresentation], O_RDONLY | O_NOFOLLOW);
    if (fd < 0) return NO;
    @try {
        struct stat info;
        if (fstat(fd, &info) != 0 || info.st_size < 0) return NO;
        unsigned long long fileSize = (unsigned long long)info.st_size;
        if ((_spoolInode && (_spoolInode != info.st_ino || _spoolDevice != info.st_dev)) || fileSize < _spoolOffset) {
            _spoolOffset = 0;
            PCLineBufferReset(&_spoolLines, 0);
        }
        _spoolInode = info.st_ino; _spoolDevice = info.st_dev;
        if (fileSize == _spoolOffset) return NO;
        // A long-unread capture file must not be mapped and parsed on the
        // launch thread. Buffer a partial line across bounded reads instead
        // of repeatedly seeking to the same oversized record.
        if (!_spoolOffset && fileSize > kSpoolStartupWindow) {
            _spoolOffset = fileSize - kSpoolStartupWindow;
            PCLineBufferReset(&_spoolLines, PCLineStartsMidway(fd, (off_t)_spoolOffset));
        }
        NSMutableData *chunk = [NSMutableData dataWithLength:kSpoolReadSize];
        ssize_t count;
        do { count = pread(fd, chunk.mutableBytes, chunk.length, (off_t)_spoolOffset); } while (count < 0 && errno == EINTR);
        if (count <= 0) return NO;
        PCSpoolReadContext context = {(__bridge void *)self, NO};
        size_t consumed = 0;
        PCLineBufferFeed(&_spoolLines, chunk.bytes, (size_t)count, PCIngestSpoolLine, &context, &consumed);
        _spoolOffset += consumed;
        if (_spoolOffset > 2000000 && !_spoolLines.length && !_spoolLines.skipping &&
            PCTruncateSpool(spoolPath, (off_t)_spoolOffset)) {
            _spoolOffset = 0;
            PCLineBufferReset(&_spoolLines, 0);
        }
        return context.changed;
    } @catch (NSException *e) {
        return NO;
    } @finally {
        close(fd);
    }
}

- (void)ingestJSONDictionaryInternal:(NSDictionary *)dict notify:(BOOL)notify
{
    PCRequestRecord *incoming = [PCRequestRecord fromDictionary:dict];
    if (!incoming || !incoming.recordId.length) return;
    [self addOrUpdateRecordInternal:incoming notify:notify];
}

- (void)ingestJSONDictionary:(NSDictionary *)dict
{
    [self ingestJSONDictionaryInternal:dict notify:YES];
}

- (void)addOrUpdateRecordInternal:(PCRequestRecord *)record notify:(BOOL)notify
{
    if (!record || !record.recordId.length) return;
    [record populateURLComponents];

    @synchronized (self) {
        PCRequestRecord *existing = _byId[record.recordId];
        if (existing) {
            if (record.method.length) existing.method = record.method;
            if (record.url.length) existing.url = record.url;
            if (record.appBundleId.length) existing.appBundleId = record.appBundleId;
            if (record.appName.length) existing.appName = record.appName;
            if (record.pid > 0) existing.pid = record.pid;
            if (record.captureSource.length) existing.captureSource = record.captureSource;
            if (record.requestHeaders.count) existing.requestHeaders = record.requestHeaders;
            if (record.requestBody.length) existing.requestBody = record.requestBody;
            if (record.statusCode != 0) existing.statusCode = record.statusCode;
            if (record.errorText.length) existing.errorText = record.errorText;
            if (record.responseHeaders.count) existing.responseHeaders = record.responseHeaders;
            if (record.responseBody.length) existing.responseBody = record.responseBody;
            if (record.mimeType.length) existing.mimeType = record.mimeType;
            if (record.tlsVersion.length) existing.tlsVersion = record.tlsVersion;
            if (record.tlsSNI.length) existing.tlsSNI = record.tlsSNI;
            if (record.cipherSuite.length) existing.cipherSuite = record.cipherSuite;
            if (record.durationMs > 0) existing.durationMs = record.durationMs;
            if (record.bytesSent > 0) existing.bytesSent = record.bytesSent;
            if (record.bytesReceived > 0) existing.bytesReceived = record.bytesReceived;
            [existing populateURLComponents];
        } else {
            [_records insertObject:record atIndex:0];
            _byId[record.recordId] = record;
            while (_records.count > kMaxStoredRecords) {
                PCRequestRecord *oldest = [_records lastObject];
                if (oldest.recordId) [_byId removeObjectForKey:oldest.recordId];
                [_records removeLastObject];
            }
        }
    }

    if (notify) {
        PCMain(^{
            [[NSNotificationCenter defaultCenter] postNotificationName:PCCaptureStoreDidChangeNotification object:self];
        });
    }
}

- (void)addOrUpdateRecord:(PCRequestRecord *)record
{
    [self addOrUpdateRecordInternal:record notify:YES];
}

- (void)clearAll
{
    @synchronized (self) {
        [_records removeAllObjects];
        [_byId removeAllObjects];
        NSString *path = PCSpoolEventsFilePath();
        _spoolOffset = PCTruncateSpool(path, -1) ? 0 : [[[NSFileManager defaultManager] attributesOfItemAtPath:path error:NULL] fileSize];
        int fd = _spoolOffset ? open([path fileSystemRepresentation], O_RDONLY | O_NOFOLLOW) : -1;
        PCLineBufferReset(&_spoolLines, _spoolOffset && (fd < 0 || PCLineStartsMidway(fd, (off_t)_spoolOffset)));
        if (fd >= 0) close(fd);
    }
    [self saveToDisk];
    PCMain(^{
        [[NSNotificationCenter defaultCenter] postNotificationName:PCCaptureStoreDidChangeNotification object:self];
    });
}

- (NSArray *)allRecords
{
    @synchronized (self) {
        return [_records copy];
    }
}

- (NSArray *)recordsFilteredByQuery:(NSString *)query
                       methodFilter:(PCMethodFilter)methodFilter
                        appBundleId:(NSString *)appBundleId
                               host:(NSString *)hostFilter
{
    NSArray *snapshot = [self allRecords];
    NSString *q = [[query ?: @"" stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] lowercaseString];
    NSString *appFilter = [appBundleId ?: @"" stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    NSString *hFilter = [[hostFilter ?: @"" stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] lowercaseString];

    NSMutableArray *result = [NSMutableArray arrayWithCapacity:snapshot.count];
    for (PCRequestRecord *r in snapshot) {
        if (appFilter.length && ![r.appBundleId isEqualToString:appFilter]) continue;
        if (hFilter.length && ![[r.host lowercaseString] isEqualToString:hFilter]) continue;

        NSString *m = [r.method uppercaseString] ?: @"GET";
        if (methodFilter == PCMethodFilterGET && ![m isEqualToString:@"GET"]) continue;
        if (methodFilter == PCMethodFilterPOST && ![m isEqualToString:@"POST"] && ![m isEqualToString:@"PUT"] && ![m isEqualToString:@"PATCH"]) continue;
        if (methodFilter == PCMethodFilterTLS && ![m isEqualToString:@"CONNECT"] && !r.tlsSNI.length) continue;
        if (methodFilter == PCMethodFilterErrors && r.errorText.length == 0 && (r.statusCode < 400 && r.statusCode != 0)) continue;

        if (q.length > 0) {
            BOOL matched = NO;
            if ([[r.url lowercaseString] rangeOfString:q].location != NSNotFound) matched = YES;
            else if ([[r.host lowercaseString] rangeOfString:q].location != NSNotFound) matched = YES;
            else if ([[r.path lowercaseString] rangeOfString:q].location != NSNotFound) matched = YES;
            else if ([[r.appName lowercaseString] rangeOfString:q].location != NSNotFound) matched = YES;
            else if ([[r.appBundleId lowercaseString] rangeOfString:q].location != NSNotFound) matched = YES;
            else if ([[r.method lowercaseString] rangeOfString:q].location != NSNotFound) matched = YES;
            else if ([[r.errorText lowercaseString] rangeOfString:q].location != NSNotFound) matched = YES;
            else if ([[r rawRequestBodyText].lowercaseString rangeOfString:q].location != NSNotFound) matched = YES;
            else if ([[r rawResponseBodyText].lowercaseString rangeOfString:q].location != NSNotFound) matched = YES;
            if (!matched) {
                for (PCArgumentItem *it in [r parsedQueryArguments]) {
                    if ([[it.name lowercaseString] rangeOfString:q].location != NSNotFound ||
                        [[it.value lowercaseString] rangeOfString:q].location != NSNotFound) {
                        matched = YES; break;
                    }
                }
            }
            if (!matched) continue;
        }
        [result addObject:r];
    }
    return result;
}

- (NSArray *)appSummaries
{
    NSArray *snapshot = [self allRecords];
    NSMutableDictionary *byApp = [NSMutableDictionary dictionary];
    for (PCRequestRecord *r in snapshot) {
        NSString *bid = r.appBundleId.length ? r.appBundleId : @"unknown.bundle";
        NSMutableDictionary *entry = byApp[bid];
        if (!entry) {
            entry = [NSMutableDictionary dictionaryWithDictionary:@{
                @"bundleId": bid,
                @"appName": r.appName.length ? r.appName : bid,
                @"count": @(0),
                @"getCount": @(0),
                @"postCount": @(0),
                @"errorCount": @(0),
                @"bytes": @(0LL)
            }];
            byApp[bid] = entry;
        }
        entry[@"count"] = @([entry[@"count"] integerValue] + 1);
        NSString *m = [r.method uppercaseString];
        if ([m isEqualToString:@"POST"] || [m isEqualToString:@"PUT"]) {
            entry[@"postCount"] = @([entry[@"postCount"] integerValue] + 1);
        } else {
            entry[@"getCount"] = @([entry[@"getCount"] integerValue] + 1);
        }
        if (r.errorText.length || r.statusCode >= 400) {
            entry[@"errorCount"] = @([entry[@"errorCount"] integerValue] + 1);
        }
        long long b = [entry[@"bytes"] longLongValue] + r.bytesSent + r.bytesReceived;
        entry[@"bytes"] = @(b);
    }
    return [[byApp allValues] sortedArrayUsingComparator:^NSComparisonResult(NSDictionary *a, NSDictionary *b) {
        return [b[@"count"] compare:a[@"count"]];
    }];
}

- (NSArray *)hostSummaries
{
    NSArray *snapshot = [self allRecords];
    NSMutableDictionary *byHost = [NSMutableDictionary dictionary];
    for (PCRequestRecord *r in snapshot) {
        NSString *h = r.host.length ? [r.host lowercaseString] : @"unknown";
        NSMutableDictionary *entry = byHost[h];
        if (!entry) {
            entry = [NSMutableDictionary dictionaryWithDictionary:@{
                @"host": h,
                @"count": @(0),
                @"getCount": @(0),
                @"postCount": @(0),
                @"errorCount": @(0),
                @"bytes": @(0LL)
            }];
            byHost[h] = entry;
        }
        entry[@"count"] = @([entry[@"count"] integerValue] + 1);
        NSString *m = [r.method uppercaseString];
        if ([m isEqualToString:@"POST"] || [m isEqualToString:@"PUT"]) {
            entry[@"postCount"] = @([entry[@"postCount"] integerValue] + 1);
        } else {
            entry[@"getCount"] = @([entry[@"getCount"] integerValue] + 1);
        }
        if (r.errorText.length || r.statusCode >= 400) {
            entry[@"errorCount"] = @([entry[@"errorCount"] integerValue] + 1);
        }
        long long b = [entry[@"bytes"] longLongValue] + r.bytesSent + r.bytesReceived;
        entry[@"bytes"] = @(b);
    }
    return [[byHost allValues] sortedArrayUsingComparator:^NSComparisonResult(NSDictionary *a, NSDictionary *b) {
        return [b[@"count"] compare:a[@"count"]];
    }];
}

- (long long)totalBytesCaptured
{
    long long total = 0;
    for (PCRequestRecord *r in [self allRecords]) {
        total += r.bytesSent + r.bytesReceived;
    }
    return total;
}

- (void)loadSampleTraffic
{
    NSTimeInterval now = [[NSDate date] timeIntervalSince1970];

    // 1. Classic Vine 2.5.1 login POST request (form-urlencoded arguments & values)
    PCRequestRecord *r1 = [[PCRequestRecord alloc] init];
    r1.timestamp = now - 24;
    r1.durationMs = 148;
    r1.appBundleId = @"com.vine.iphone";
    r1.appName = @"Vine";
    r1.pid = 412;
    r1.captureSource = @"Substrate Hook";
    r1.method = @"POST";
    r1.url = @"https://api.vineapp.com/users/authenticate?device=iphone4s&locale=en_US";
    r1.requestHeaders = @{
        @"User-Agent": @"vine/2.5.1 (iPhone; iOS 6.1.3; Scale/2.00)",
        @"X-Vine-Client": @"ios/2.5.1",
        @"Content-Type": @"application/x-www-form-urlencoded; charset=utf-8",
        @"Accept-Language": @"en-us"
    };
    r1.requestBody = [@"username=legacy_tester%40example.com&password=hunter2_demo_token&deviceToken=9f8e7d6c5b4a3210" dataUsingEncoding:NSUTF8StringEncoding];
    r1.statusCode = 200;
    r1.mimeType = @"application/json";
    r1.responseHeaders = @{
        @"Content-Type": @"application/json; charset=utf-8",
        @"Set-Cookie": @"vine_session=s%3A98172638172.abc123xyz; Path=/; HttpOnly"
    };
    r1.responseBody = [@"{\"success\":true,\"data\":{\"userId\":90817231,\"username\":\"legacy_tester\",\"key\":\"90817231-48f9a1b2c3d4e5\",\"avatarUrl\":\"https://media.divine.video/avatars/default.jpg\"}}" dataUsingEncoding:NSUTF8StringEncoding];
    r1.bytesSent = 384;
    r1.bytesReceived = 296;
    [self addOrUpdateRecordInternal:r1 notify:NO];

    // 2. Classic YouTube v1.1 GET request with query parameters & GData headers
    PCRequestRecord *r2 = [[PCRequestRecord alloc] init];
    r2.timestamp = now - 18;
    r2.durationMs = 215;
    r2.appBundleId = @"com.google.ios.youtube";
    r2.appName = @"YouTube";
    r2.pid = 489;
    r2.captureSource = @"Substrate Hook";
    r2.method = @"GET";
    r2.url = @"http://gdata.youtube.com/feeds/api/standardfeeds/US/most_popular?v=2&alt=jsonc&max-results=15&start-index=1&format=5";
    r2.requestHeaders = @{
        @"User-Agent": @"YouTube/1.1.0.4136 CFNetwork/609.1.4 Darwin/13.0.0",
        @"X-GData-Device": @"device-id=\"a1b2c3d4\", platform=\"iPhone 5,2\"",
        @"GData-Version": @"2.1"
    };
    r2.statusCode = 410;
    r2.errorText = @"HTTP 410 Gone (Legacy GData v2 endpoint retired)";
    r2.mimeType = @"application/json";
    r2.responseHeaders = @{@"Content-Type": @"application/json; charset=UTF-8", @"Server": @"GSE"};
    r2.responseBody = [@"{\"error\":{\"code\":410,\"message\":\"NoLongerAvailableException: GData API v2 has been retired. Use Data API v3 or Innertube.\",\"documentationUrl\":\"https://developers.google.com/youtube/v3\"}}" dataUsingEncoding:NSUTF8StringEncoding];
    r2.bytesSent = 312;
    r2.bytesReceived = 248;
    [self addOrUpdateRecordInternal:r2 notify:NO];

    // 3. Unofficial / Third-Party Client JSON POST request (inspecting JSON body keys & values)
    PCRequestRecord *r3 = [[PCRequestRecord alloc] init];
    r3.timestamp = now - 11;
    r3.durationMs = 96;
    r3.appBundleId = @"com.unofficial.legacygram";
    r3.appName = @"LegacyGram";
    r3.pid = 517;
    r3.captureSource = @"Substrate Hook";
    r3.method = @"POST";
    r3.url = @"https://i.instagram.com/api/v1/feed/timeline/?rank_token=8172_99a1&is_pull_to_refresh=1";
    r3.requestHeaders = @{
        @"User-Agent": @"Instagram 3.4.2 (iPhone4,1; iPhone OS 6_1_3; en_US; en) AppleWebKit/420+",
        @"Content-Type": @"application/json; charset=utf-8",
        @"Cookie": @"ds_user_id=1928374; sessionid=IGSC98172398172; csrftoken=9a8b7c6d5e"
    };
    r3.requestBody = [@"{\"_csrftoken\":\"9a8b7c6d5e\",\"_uuid\":\"F81D4FAE-7DEC-11D0-A765-00A0C91E6BF6\",\"phone_id\":\"31415926-5358-9793\",\"battery_level\":87,\"is_charging\":true,\"seen_posts\":[\"309182_1\",\"309182_2\"]}" dataUsingEncoding:NSUTF8StringEncoding];
    r3.statusCode = 200;
    r3.mimeType = @"application/json";
    r3.responseHeaders = @{@"Content-Type": @"application/json; charset=utf-8"};
    r3.responseBody = [@"{\"status\":\"ok\",\"num_results\":1,\"more_available\":true,\"next_max_id\":\"309182_99\",\"items\":[{\"id\":\"309182_1\",\"caption\":{\"text\":\"Restoring classic iOS 5-10 apps with PCAPiOS!\"}}]}" dataUsingEncoding:NSUTF8StringEncoding];
    r3.bytesSent = 468;
    r3.bytesReceived = 342;
    [self addOrUpdateRecordInternal:r3 notify:NO];

    // 4. Broken Legacy App failing OS TLS 1.0 handshake (-1200) + Proxy TLS ClientHello SNI capture
    PCRequestRecord *r4 = [[PCRequestRecord alloc] init];
    r4.timestamp = now - 4;
    r4.durationMs = 64;
    r4.appBundleId = @"com.yahoo.weather";
    r4.appName = @"Yahoo! Weather";
    r4.pid = 540;
    r4.captureSource = @"HTTP Proxy (CONNECT)";
    r4.method = @"GET";
    r4.url = @"https://avi-weather.partner.yahoo.com/v1/public/yql?q=select%20*%20from%20weather.forecast%20where%20woeid%3D796597&format=json";
    r4.tlsSNI = @"avi-weather.partner.yahoo.com";
    r4.tlsVersion = @"TLS 1.0 (0x0301)";
    r4.cipherSuite = @"18 legacy cipher suites offered";
    r4.requestHeaders = @{
        @"User-Agent": @"YWeather/1.0.2 (iPad2,1; iOS 5.1.1)",
        @"Accept": @"application/json"
    };
    r4.statusCode = 0;
    r4.errorText = @"NSURLErrorDomain -1200 (TLS 1.0 rejected by modern server — tap Replay with Modern TLS)";
    r4.bytesSent = 214;
    r4.bytesReceived = 0;
    [self addOrUpdateRecordInternal:r4 notify:NO];

    [self saveToDisk];
    PCMain(^{
        [[NSNotificationCenter defaultCenter] postNotificationName:PCCaptureStoreDidChangeNotification object:self];
    });
}

@end
