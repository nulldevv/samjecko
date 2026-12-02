#import "TSClient.h"
#import "TSHTTPRequest.h"
#import "TSCommon.h"
#import "TSFoundationCompatibility.h"
#pragma clang diagnostic ignored "-Wunguarded-availability"

@interface TSClient ()
@property (nonatomic, strong) NSMutableArray *internalNodes;
@property (nonatomic) BOOL isOffline;
@property (nonatomic) BOOL isLoading;
@end

@implementation TSClient

+ (instancetype)sharedClient
{
    static TSClient *shared;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        shared = [[TSClient alloc] init];
        [shared loadCachedNodes];
    });
    return shared;
}

- (instancetype)init
{
    self = [super init];
    if (self) {
        _internalNodes = [NSMutableArray array];
    }
    return self;
}

- (NSArray *)cachedNodes
{
    return [self.internalNodes copy];
}

#pragma mark - Cache

- (NSString *)cacheFilePath
{
    NSArray *paths = NSSearchPathForDirectoriesInDomains(NSCachesDirectory, NSUserDomainMask, YES);
    NSString *cacheDir = paths.firstObject;
    return [cacheDir stringByAppendingPathComponent:@"ts_nodes_cache.json"];
}

- (void)loadCachedNodes
{
    NSString *path = [self cacheFilePath];
    NSData *data = [NSData dataWithContentsOfFile:path];
    if (!data.length) return;

    NSError *err = nil;
    id json = [NSJSONSerialization JSONObjectWithData:data options:0 error:&err];
    if ([json isKindOfClass:[NSArray class]]) {
        [self.internalNodes removeAllObjects];
        for (NSDictionary *d in json) {
            TSNode *node = [TSNode nodeFromTailscaleDictionary:d];
            if (node) [self.internalNodes addObject:node];
        }
        TSLog(@"Loaded %lu nodes from disk cache", (unsigned long)self.internalNodes.count);
    }
}

- (void)saveNodesToCache:(NSArray *)nodes
{
    NSMutableArray *arr = [NSMutableArray arrayWithCapacity:nodes.count];
    for (TSNode *node in nodes) {
        [arr addObject:[node dictionaryRepresentation]];
    }
    NSError *err = nil;
    NSData *data = [NSJSONSerialization dataWithJSONObject:arr options:0 error:&err];
    if (data) {
        [data writeToFile:[self cacheFilePath] atomically:YES];
    }
}

- (void)clearCache
{
    [self.internalNodes removeAllObjects];
    [[NSFileManager defaultManager] removeItemAtPath:[self cacheFilePath] error:nil];
}

#pragma mark - Request Helper

- (TSHTTPRequest *)requestForMethod:(NSString *)method path:(NSString *)path
{
    TSAccount *acc = [TSAccount sharedAccount];
    NSString *base = [acc effectiveBaseURL];
    NSURL *url = [NSURL URLWithString:base];
    NSString *host = url.host ?: @"api.tailscale.com";
    BOOL secure = ![url.scheme.lowercaseString isEqualToString:@"http"];
    NSInteger port = url.port ? url.port.integerValue : (secure ? 443 : 80);

    NSString *fullPath = path;
    if (url.path.length && ![url.path isEqualToString:@"/"]) {
        fullPath = [url.path stringByAppendingPathComponent:path];
    }

    TSHTTPRequest *req = [TSHTTPRequest requestWithMethod:method host:host path:fullPath];
    req.port = port;
    req.secure = secure;
    // Official API credentials must only be sent to a verified server.
    // Custom backends retain their existing self-signed behavior for now.
    req.verifyTLS = (acc.accountType == TSAccountTypeTailscale);

    NSMutableDictionary *headers = [NSMutableDictionary dictionary];
    headers[@"User-Agent"] = @"Tailscale-iOS6/0.1.0";
    headers[@"Accept"] = @"application/json";

    if (acc.apiKey.length) {
        headers[@"Authorization"] = [NSString stringWithFormat:@"Bearer %@", acc.apiKey];
    }
    req.headers = headers;
    return req;
}

#pragma mark - API Calls

- (void)fetchNodesWithCompletion:(TSNodesCallback)completion
{
    TSAccount *acc = [TSAccount sharedAccount];

    // Demo Mode: return built-in sample cluster
    if (acc.accountType == TSAccountTypeDemo) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            if (!self.internalNodes.count) {
                [self.internalNodes addObjectsFromArray:[TSNode sampleNodes]];
            }
            self.isOffline = NO;
            if (completion) completion([self.internalNodes copy], nil);
            [[NSNotificationCenter defaultCenter] postNotificationName:TSNodesDidUpdateNotification object:nil];
        });
        return;
    }

    self.isLoading = YES;

    if (acc.accountType == TSAccountTypeHeadscale) {
        // Headscale /api/v1/node
        TSHTTPRequest *req = [self requestForMethod:@"GET" path:@"/api/v1/node"];
        __weak typeof(self) weakSelf = self;
        req.onComplete = ^(NSInteger status, NSData *body, NSError *error) {
            __strong typeof(weakSelf) strongSelf = weakSelf;
            strongSelf.isLoading = NO;
            if (error || status < 200 || status >= 300) {
                strongSelf.isOffline = YES;
                NSString *message = (status == 401 || status == 403) ?
                    L(@"Headscale rejected this API key. Create an API key with 'headscale apikeys create' on your server. A preauth key is for enrolling a VPN client and cannot be used here. Check whether the API key has expired.") :
                    [NSString stringWithFormat:L(@"Headscale API returned HTTP %ld. Check the server URL and its /api/v1 endpoint."), (long)status];
                if (completion) completion(strongSelf.cachedNodes, error ?: TSMakeError(status, message));
                return;
            }
            strongSelf.isOffline = NO;
            id json = [NSJSONSerialization JSONObjectWithData:body ?: [NSData data] options:0 error:nil];
            NSArray *nodesJson = [json isKindOfClass:[NSDictionary class]] ? json[@"nodes"] : nil;
            NSMutableArray *list = [NSMutableArray array];
            for (NSDictionary *d in nodesJson) {
                TSNode *node = [TSNode nodeFromHeadscaleDictionary:d];
                if (node) [list addObject:node];
            }
            [strongSelf.internalNodes setArray:list];
            [strongSelf saveNodesToCache:list];
            acc.lastSyncDate = [NSDate date];
            [acc save];
            if (completion) completion(list, nil);
            [[NSNotificationCenter defaultCenter] postNotificationName:TSNodesDidUpdateNotification object:nil];
        };
        [req start];
        return;
    }

    if (acc.accountType == TSAccountTypeLocalDaemon) {
        // Tailscale local daemon: /localapi/v0/status
        TSHTTPRequest *req = [self requestForMethod:@"GET" path:@"/localapi/v0/status"];
        __weak typeof(self) weakSelf = self;
        req.onComplete = ^(NSInteger status, NSData *body, NSError *error) {
            __strong typeof(weakSelf) strongSelf = weakSelf;
            strongSelf.isLoading = NO;
            if (error || status < 200 || status >= 300) {
                strongSelf.isOffline = YES;
                if (completion) completion(strongSelf.cachedNodes, error ?: TSMakeError(status, L(@"Daemon returned error")));
                return;
            }
            strongSelf.isOffline = NO;
            id json = [NSJSONSerialization JSONObjectWithData:body ?: [NSData data] options:0 error:nil];
            NSMutableArray *list = [NSMutableArray array];
            if ([json isKindOfClass:[NSDictionary class]]) {
                NSDictionary *selfNode = json[@"Self"];
                if (selfNode) {
                    TSNode *s = [TSNode nodeFromLocalStatusDictionary:selfNode peerKey:@"self"];
                    if (s) [list addObject:s];
                }
                NSDictionary *peers = json[@"Peer"];
                if ([peers isKindOfClass:[NSDictionary class]]) {
                    for (NSString *key in peers) {
                        TSNode *p = [TSNode nodeFromLocalStatusDictionary:peers[key] peerKey:key];
                        if (p) [list addObject:p];
                    }
                }
            }
            [strongSelf.internalNodes setArray:list];
            [strongSelf saveNodesToCache:list];
            acc.lastSyncDate = [NSDate date];
            [acc save];
            if (completion) completion(list, nil);
            [[NSNotificationCenter defaultCenter] postNotificationName:TSNodesDidUpdateNotification object:nil];
        };
        [req start];
        return;
    }

    // Default: Official Tailscale SaaS API (/api/v2/tailnet/{tailnet}/devices)
    NSString *tailnet = acc.tailnet.length ? acc.tailnet : @"-";
    NSString *path = [NSString stringWithFormat:@"/api/v2/tailnet/%@/devices?fields=all", tailnet];
    TSHTTPRequest *req = [self requestForMethod:@"GET" path:path];

    __weak typeof(self) weakSelf = self;
    req.onComplete = ^(NSInteger status, NSData *body, NSError *error) {
        __strong typeof(weakSelf) strongSelf = weakSelf;
        strongSelf.isLoading = NO;
        if (error || status < 200 || status >= 300) {
            strongSelf.isOffline = YES;
            TSLog(@"Tailscale API error: %ld %@", (long)status, error.localizedDescription);
            if (completion) completion(strongSelf.cachedNodes, error ?: TSMakeError(status, L(@"Failed to fetch Tailnet devices")));
            return;
        }
        strongSelf.isOffline = NO;
        id json = [NSJSONSerialization JSONObjectWithData:body ?: [NSData data] options:0 error:nil];
        NSArray *devicesJson = [json isKindOfClass:[NSDictionary class]] ? json[@"devices"] : nil;
        NSMutableArray *list = [NSMutableArray array];
        for (NSDictionary *d in devicesJson) {
            TSNode *node = [TSNode nodeFromTailscaleDictionary:d];
            if (node) [list addObject:node];
        }
        [strongSelf.internalNodes setArray:list];
        [strongSelf saveNodesToCache:list];
        acc.lastSyncDate = [NSDate date];
        [acc save];
        if (completion) completion(list, nil);
        [[NSNotificationCenter defaultCenter] postNotificationName:TSNodesDidUpdateNotification object:nil];
    };
    [req start];
}

- (void)fetchDeviceDetails:(NSString *)nodeId completion:(TSDeviceCallback)completion
{
    TSAccount *acc = [TSAccount sharedAccount];
    if (acc.accountType == TSAccountTypeDemo) {
        for (TSNode *n in self.internalNodes) {
            if ([n.nodeId isEqualToString:nodeId]) {
                if (completion) completion(n, nil);
                return;
            }
        }
        if (completion) completion(nil, TSMakeError(404, L(@"Node not found")));
        return;
    }

    NSString *path = [NSString stringWithFormat:@"/api/v2/device/%@", nodeId];
    TSHTTPRequest *req = [self requestForMethod:@"GET" path:path];
    req.onComplete = ^(NSInteger status, NSData *body, NSError *error) {
        if (error || status < 200 || status >= 300) {
            if (completion) completion(nil, error ?: TSMakeError(status, L(@"Device details failed")));
            return;
        }
        id json = [NSJSONSerialization JSONObjectWithData:body ?: [NSData data] options:0 error:nil];
        TSNode *node = [TSNode nodeFromTailscaleDictionary:json];
        if (completion) completion(node, nil);
    };
    [req start];
}

- (void)setDeviceAuthorized:(NSString *)nodeId authorized:(BOOL)authorized completion:(TSActionCallback)completion
{
    TSAccount *acc = [TSAccount sharedAccount];
    if (acc.accountType == TSAccountTypeDemo) {
        for (TSNode *n in self.internalNodes) {
            if ([n.nodeId isEqualToString:nodeId]) {
                n.isAuthorized = authorized;
                break;
            }
        }
        if (completion) completion(YES, nil);
        [[NSNotificationCenter defaultCenter] postNotificationName:TSNodesDidUpdateNotification object:nil];
        return;
    }

    NSString *path = [NSString stringWithFormat:@"/api/v2/device/%@/authorized", nodeId];
    TSHTTPRequest *req = [self requestForMethod:@"POST" path:path];
    req.body = [NSJSONSerialization dataWithJSONObject:@{ @"authorized": @(authorized) } options:0 error:nil];
    [req.headers setValue:@"application/json" forKey:@"Content-Type"];

    req.onComplete = ^(NSInteger status, NSData *body, NSError *error) {
        BOOL ok = (!error && status >= 200 && status < 300);
        if (completion) completion(ok, error);
    };
    [req start];
}

- (void)deleteDevice:(NSString *)nodeId completion:(TSActionCallback)completion
{
    TSAccount *acc = [TSAccount sharedAccount];
    if (acc.accountType == TSAccountTypeDemo) {
        TSNode *found = nil;
        for (TSNode *n in self.internalNodes) {
            if ([n.nodeId isEqualToString:nodeId]) {
                found = n;
                break;
            }
        }
        if (found) [self.internalNodes removeObject:found];
        if (completion) completion(YES, nil);
        [[NSNotificationCenter defaultCenter] postNotificationName:TSNodesDidUpdateNotification object:nil];
        return;
    }

    NSString *path = [NSString stringWithFormat:@"/api/v2/device/%@", nodeId];
    TSHTTPRequest *req = [self requestForMethod:@"DELETE" path:path];
    req.onComplete = ^(NSInteger status, NSData *body, NSError *error) {
        BOOL ok = (!error && status >= 200 && status < 300);
        if (completion) completion(ok, error);
    };
    [req start];
}

- (void)setDeviceRoutes:(NSString *)nodeId routes:(NSArray *)routes completion:(TSActionCallback)completion
{
    TSAccount *acc = [TSAccount sharedAccount];
    if (acc.accountType == TSAccountTypeDemo) {
        for (TSNode *n in self.internalNodes) {
            if ([n.nodeId isEqualToString:nodeId]) {
                n.enabledRoutes = routes;
                n.isExitNode = [routes containsObject:@"0.0.0.0/0"];
                break;
            }
        }
        if (completion) completion(YES, nil);
        [[NSNotificationCenter defaultCenter] postNotificationName:TSNodesDidUpdateNotification object:nil];
        return;
    }

    NSString *path = [NSString stringWithFormat:@"/api/v2/device/%@/routes", nodeId];
    TSHTTPRequest *req = [self requestForMethod:@"POST" path:path];
    req.body = [NSJSONSerialization dataWithJSONObject:@{ @"routes": routes ?: @[] } options:0 error:nil];
    [req.headers setValue:@"application/json" forKey:@"Content-Type"];

    req.onComplete = ^(NSInteger status, NSData *body, NSError *error) {
        BOOL ok = (!error && status >= 200 && status < 300);
        if (completion) completion(ok, error);
    };
    [req start];
}

- (void)fetchDERPMapWithCompletion:(TSDERPCallback)completion
{
    TSHTTPRequest *req = [TSHTTPRequest requestWithMethod:@"GET" host:@"controlplane.tailscale.com" path:@"/derpmap/default"];
    req.port = 443;
    req.secure = YES;
    req.verifyTLS = YES;

    req.onComplete = ^(NSInteger status, NSData *body, NSError *error) {
        if (error || status < 200 || status >= 300) {
            // Fallback to offline default regions
            if (completion) completion([TSDERPRegion defaultRegions], nil);
            return;
        }
        id json = [NSJSONSerialization JSONObjectWithData:body ?: [NSData data] options:0 error:nil];
        NSDictionary *regionsDict = [json isKindOfClass:[NSDictionary class]] ? json[@"Regions"] : nil;
        if (!regionsDict) {
            if (completion) completion([TSDERPRegion defaultRegions], nil);
            return;
        }
        NSMutableArray *regions = [NSMutableArray array];
        for (NSString *key in regionsDict) {
            NSDictionary *r = regionsDict[key];
            NSInteger regId = [r[@"RegionID"] integerValue];
            NSString *code = r[@"RegionCode"] ?: key;
            NSString *name = r[@"RegionName"] ?: code;
            NSArray *nodes = r[@"Nodes"];
            NSString *host = @"";
            NSString *ipv4 = @"";
            if ([nodes isKindOfClass:[NSArray class]] && nodes.count > 0) {
                NSDictionary *firstNode = nodes[0];
                host = firstNode[@"HostName"] ?: @"";
                ipv4 = firstNode[@"IPv4"] ?: @"";
            }
            [regions addObject:[TSDERPRegion regionWithId:regId code:code name:name host:host ip:ipv4]];
        }
        [regions sortUsingComparator:^NSComparisonResult(TSDERPRegion *a, TSDERPRegion *b) {
            return [@(a.regionId) compare:@(b.regionId)];
        }];
        if (completion) completion(regions, nil);
    };
    [req start];
}

- (void)fetchDNSPreferencesWithCompletion:(TSDNSCallback)completion
{
    TSAccount *acc = [TSAccount sharedAccount];
    NSString *tailnet = acc.tailnet.length ? acc.tailnet : @"-";
    NSString *path = [NSString stringWithFormat:@"/api/v2/tailnet/%@/dns/preferences", tailnet];
    TSHTTPRequest *req = [self requestForMethod:@"GET" path:path];
    req.onComplete = ^(NSInteger status, NSData *body, NSError *error) {
        if (error || status < 200 || status >= 300) {
            if (completion) completion(nil, error);
            return;
        }
        id json = [NSJSONSerialization JSONObjectWithData:body ?: [NSData data] options:0 error:nil];
        if (completion) completion([json isKindOfClass:[NSDictionary class]] ? json : @{}, nil);
    };
    [req start];
}

@end
