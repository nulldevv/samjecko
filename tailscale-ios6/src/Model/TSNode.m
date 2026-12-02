#import "TSNode.h"
#import "TSCommon.h"
#pragma clang diagnostic ignored "-Wunguarded-availability"

@implementation TSNode

- (id)copyWithZone:(NSZone *)zone
{
    TSNode *copy = [[[self class] allocWithZone:zone] init];
    copy.nodeId = self.nodeId;
    copy.name = self.name;
    copy.hostname = self.hostname;
    copy.user = self.user;
    copy.os = self.os;
    copy.clientVersion = self.clientVersion;
    copy.addresses = [self.addresses copy];
    copy.endpoints = [self.endpoints copy];
    copy.isOnline = self.isOnline;
    copy.isExitNode = self.isExitNode;
    copy.isExitNodeOption = self.isExitNodeOption;
    copy.isSubnetRouter = self.isSubnetRouter;
    copy.advertisedRoutes = [self.advertisedRoutes copy];
    copy.enabledRoutes = [self.enabledRoutes copy];
    copy.tags = [self.tags copy];
    copy.isAuthorized = self.isAuthorized;
    copy.isExternal = self.isExternal;
    copy.lastSeen = self.lastSeen;
    copy.created = self.created;
    copy.expires = self.expires;
    copy.keyExpiryDisabled = self.keyExpiryDisabled;
    copy.derpRegion = self.derpRegion;
    copy.latencyMs = self.latencyMs;
    copy.sshEnabled = self.sshEnabled;
    copy.machineKey = self.machineKey;
    copy.nodeKey = self.nodeKey;
    return copy;
}

- (NSString *)primaryIPv4
{
    for (NSString *addr in self.addresses) {
        if ([addr rangeOfString:@"."].location != NSNotFound && [addr rangeOfString:@":"].location == NSNotFound) {
            return addr;
        }
    }
    return nil;
}

- (NSString *)primaryIPv6
{
    for (NSString *addr in self.addresses) {
        if ([addr rangeOfString:@":"].location != NSNotFound) {
            return addr;
        }
    }
    return nil;
}

- (NSString *)directEndpointHost
{
    NSString *fallbackHost = nil;
    for (NSString *ep in self.endpoints) {
        if ([ep hasPrefix:@"["]) continue; // skip IPv6 endpoint
        NSRange colon = [ep rangeOfString:@":" options:NSBackwardsSearch];
        NSString *host = (colon.location != NSNotFound) ? [ep substringToIndex:colon.location] : ep;
        if ([host hasPrefix:@"192.168."] || [host hasPrefix:@"10."] || [host hasPrefix:@"172."]) {
            return host; // Prefer LAN endpoint
        }
        if (!fallbackHost) fallbackHost = host;
    }
    return fallbackHost;
}

- (int)directEndpointPort
{
    NSString *targetHost = [self directEndpointHost];
    if (!targetHost) return 41641;
    for (NSString *ep in self.endpoints) {
        if ([ep hasPrefix:targetHost]) {
            NSRange colon = [ep rangeOfString:@":" options:NSBackwardsSearch];
            if (colon.location != NSNotFound) {
                int p = [[ep substringFromIndex:colon.location + 1] intValue];
                if (p > 0) return p;
            }
        }
    }
    return 41641;
}

- (NSString *)fqdn
{
    if (self.name.length && [self.name rangeOfString:@"."].location != NSNotFound) {
        return self.name;
    }
    if (self.hostname.length) {
        return [NSString stringWithFormat:@"%@.ts.net", self.hostname];
    }
    return self.name ?: @"node.ts.net";
}

- (NSString *)osDisplayName
{
    NSString *raw = [self.os lowercaseString];
    if ([raw rangeOfString:@"darwin"].location != NSNotFound || [raw rangeOfString:@"macos"].location != NSNotFound) return @"macOS";
    if ([raw rangeOfString:@"ios"].location != NSNotFound) return @"iOS";
    if ([raw rangeOfString:@"linux"].location != NSNotFound) return @"Linux";
    if ([raw rangeOfString:@"windows"].location != NSNotFound) return @"Windows";
    if ([raw rangeOfString:@"android"].location != NSNotFound) return @"Android";
    if ([raw rangeOfString:@"bsd"].location != NSNotFound) return @"FreeBSD";
    if ([raw rangeOfString:@"synology"].location != NSNotFound) return @"Synology";
    return self.os.length ? self.os : @"Device";
}

- (NSString *)statusDescription
{
    if (self.isOnline) {
        return L(@"Online");
    }
    if (self.lastSeen) {
        return [NSString stringWithFormat:L(@"Last seen %@"), TSFormatRelativeDate(self.lastSeen)];
    }
    return L(@"Offline");
}

static NSDate *TSParseISO8601(NSString *str)
{
    if (!str || ![str isKindOfClass:[NSString class]] || str.length < 10) return nil;
    static NSDateFormatter *utcFormatter;
    static NSDateFormatter *offsetFormatter;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        utcFormatter = [[NSDateFormatter alloc] init];
        utcFormatter.locale = [[NSLocale alloc] initWithLocaleIdentifier:@"en_US_POSIX"];
        utcFormatter.timeZone = [NSTimeZone timeZoneForSecondsFromGMT:0];
        utcFormatter.dateFormat = @"yyyy-MM-dd'T'HH:mm:ss'Z'";

        offsetFormatter = [[NSDateFormatter alloc] init];
        offsetFormatter.locale = [[NSLocale alloc] initWithLocaleIdentifier:@"en_US_POSIX"];
        offsetFormatter.dateFormat = @"yyyy-MM-dd'T'HH:mm:ssZ";
    });
    // Truncate sub-second digits if needed for older iOS formatters
    NSRange dot = [str rangeOfString:@"."];
    if (dot.location != NSNotFound) {
        NSRange z = [str rangeOfString:@"Z" options:NSBackwardsSearch];
        if (z.location != NSNotFound && z.location > dot.location) {
            str = [NSString stringWithFormat:@"%@Z", [str substringToIndex:dot.location]];
        }
    }
    if ([str hasSuffix:@"Z"]) {
        NSDate *d = [utcFormatter dateFromString:str];
        if (d) return d;
    }
    return [offsetFormatter dateFromString:str];
}

+ (instancetype)nodeFromTailscaleDictionary:(NSDictionary *)dict
{
    if (![dict isKindOfClass:[NSDictionary class]]) return nil;
    TSNode *n = [[TSNode alloc] init];
    n.nodeId = [dict[@"id"] description] ?: [dict[@"nodeId"] description];
    n.name = dict[@"name"] ?: dict[@"hostname"];
    n.hostname = dict[@"hostname"] ?: dict[@"name"];
    n.user = dict[@"user"] ?: dict[@"owner"];
    n.os = dict[@"os"] ?: @"linux";
    n.clientVersion = dict[@"clientVersion"];
    n.addresses = [dict[@"addresses"] isKindOfClass:[NSArray class]] ? dict[@"addresses"] : @[];
    n.endpoints = [dict[@"endpoints"] isKindOfClass:[NSArray class]] ? dict[@"endpoints"] : @[];
    n.tags = [dict[@"tags"] isKindOfClass:[NSArray class]] ? dict[@"tags"] : @[];
    n.isAuthorized = [dict[@"authorized"] != nil ? dict[@"authorized"] : dict[@"isAuthorized"] boolValue];
    n.isExternal = [dict[@"isExternal"] boolValue];
    n.keyExpiryDisabled = [dict[@"keyExpiryDisabled"] boolValue];
    n.lastSeen = TSParseISO8601(dict[@"lastSeen"]);
    n.created = TSParseISO8601(dict[@"created"]);
    n.expires = TSParseISO8601(dict[@"expires"]);
    n.machineKey = dict[@"machineKey"];
    n.nodeKey = dict[@"nodeKey"];

    if (dict[@"derpRegion"]) n.derpRegion = dict[@"derpRegion"];
    if (dict[@"latencyMs"]) n.latencyMs = [dict[@"latencyMs"] integerValue];

    // Connectivity & Exit node detection
    NSDictionary *conn = [dict[@"clientConnectivity"] isKindOfClass:[NSDictionary class]] ? dict[@"clientConnectivity"] : nil;
    if (conn) {
        if ([conn[@"endpoints"] isKindOfClass:[NSArray class]]) {
            n.endpoints = conn[@"endpoints"];
        }
        if (conn[@"derp"]) {
            n.derpRegion = conn[@"derp"];
        }
        if (conn[@"latencyMs"]) {
            n.latencyMs = [conn[@"latencyMs"] integerValue];
        }
        NSDictionary *latMap = [conn[@"latency"] isKindOfClass:[NSDictionary class]] ? conn[@"latency"] : nil;
        if (latMap.count > 0) {
            NSString *bestRegion = nil;
            double bestLat = 999999.0;
            for (NSString *regionName in latMap) {
                NSDictionary *entry = latMap[regionName];
                if ([entry isKindOfClass:[NSDictionary class]]) {
                    double ms = [entry[@"latencyMs"] doubleValue];
                    if ([entry[@"preferred"] boolValue]) {
                        bestRegion = regionName;
                        bestLat = ms;
                        break;
                    }
                    if (ms > 0 && ms < bestLat) {
                        bestLat = ms;
                        bestRegion = regionName;
                    }
                }
            }
            if (bestRegion) {
                n.derpRegion = bestRegion;
                n.latencyMs = (NSInteger)(bestLat + 0.5);
            }
        }
        if (conn[@"connected"] != nil) {
            n.isOnline = [conn[@"connected"] boolValue];
        }
    }

    if (dict[@"connectedToControl"] != nil) {
        n.isOnline = [dict[@"connectedToControl"] boolValue];
    } else if (dict[@"isOnline"] != nil) {
        n.isOnline = [dict[@"isOnline"] boolValue];
    } else if (!conn && n.lastSeen && -[n.lastSeen timeIntervalSinceNow] < 180) {
        n.isOnline = YES;
    }

    // Routes
    id routes = dict[@"routes"] ?: dict[@"advertisedRoutes"];
    if ([routes isKindOfClass:[NSArray class]]) {
        n.advertisedRoutes = routes;
        for (NSString *r in routes) {
            if ([r isEqualToString:@"0.0.0.0/0"] || [r isEqualToString:@"::/0"]) {
                n.isExitNodeOption = YES;
            } else if ([r rangeOfString:@"/"].location != NSNotFound) {
                n.isSubnetRouter = YES;
            }
        }
    }
    id enabled = dict[@"enabledRoutes"];
    if ([enabled isKindOfClass:[NSArray class]]) {
        n.enabledRoutes = enabled;
        for (NSString *r in enabled) {
            if ([r isEqualToString:@"0.0.0.0/0"] || [r isEqualToString:@"::/0"]) {
                n.isExitNode = YES;
            }
        }
    }

    // SSH check
    n.sshEnabled = [dict[@"sshEnabled"] boolValue] || [dict[@"tailscaleSSH"] boolValue] || [dict[@"ssh"] boolValue];

    return n;
}

+ (instancetype)nodeFromHeadscaleDictionary:(NSDictionary *)dict
{
    if (![dict isKindOfClass:[NSDictionary class]]) return nil;
    TSNode *n = [[TSNode alloc] init];
    n.nodeId = [dict[@"id"] description];
    n.name = dict[@"givenName"] ?: dict[@"name"];
    n.hostname = dict[@"name"] ?: dict[@"givenName"];
    NSDictionary *userDict = [dict[@"user"] isKindOfClass:[NSDictionary class]] ? dict[@"user"] : nil;
    n.user = userDict ? userDict[@"name"] : [dict[@"user"] description];
    n.os = dict[@"os"] ?: @"linux";
    n.addresses = [dict[@"ipAddresses"] isKindOfClass:[NSArray class]] ? dict[@"ipAddresses"] : @[];
    n.lastSeen = TSParseISO8601(dict[@"lastSeen"]);
    n.created = TSParseISO8601(dict[@"createdAt"]);
    n.expires = TSParseISO8601(dict[@"expiry"]);
    n.isOnline = [dict[@"online"] boolValue] || (n.lastSeen && -[n.lastSeen timeIntervalSinceNow] < 180);
    n.nodeKey = dict[@"nodeKey"];
    n.machineKey = dict[@"machineKey"];
    return n;
}

+ (instancetype)nodeFromLocalStatusDictionary:(NSDictionary *)dict peerKey:(NSString *)key
{
    if (![dict isKindOfClass:[NSDictionary class]]) return nil;
    TSNode *n = [[TSNode alloc] init];
    n.nodeId = key ?: [dict[@"ID"] description];
    n.name = dict[@"HostName"] ?: dict[@"DNSName"];
    n.hostname = dict[@"HostName"];
    n.os = dict[@"OS"] ?: @"linux";
    n.addresses = [dict[@"TailscaleIPs"] isKindOfClass:[NSArray class]] ? dict[@"TailscaleIPs"] : @[];
    n.isOnline = [dict[@"Online"] boolValue] || [dict[@"Active"] boolValue];
    n.lastSeen = TSParseISO8601(dict[@"LastSeen"]);
    n.derpRegion = [dict[@"Relay"] description];
    n.isExitNode = [dict[@"ExitNode"] boolValue];
    n.isExitNodeOption = [dict[@"ExitNodeOption"] boolValue];
    n.sshEnabled = [dict[@"TailscaleSSHEnabled"] boolValue];
    return n;
}

- (NSDictionary *)dictionaryRepresentation
{
    NSMutableDictionary *d = [NSMutableDictionary dictionary];
    if (self.nodeId) d[@"id"] = self.nodeId;
    if (self.name) d[@"name"] = self.name;
    if (self.hostname) d[@"hostname"] = self.hostname;
    if (self.user) d[@"user"] = self.user;
    if (self.os) d[@"os"] = self.os;
    if (self.clientVersion) d[@"clientVersion"] = self.clientVersion;
    if (self.addresses) d[@"addresses"] = self.addresses;
    if (self.endpoints) d[@"endpoints"] = self.endpoints;
    d[@"isOnline"] = @(self.isOnline);
    d[@"isExitNode"] = @(self.isExitNode);
    d[@"isExitNodeOption"] = @(self.isExitNodeOption);
    d[@"isSubnetRouter"] = @(self.isSubnetRouter);
    if (self.advertisedRoutes) d[@"advertisedRoutes"] = self.advertisedRoutes;
    if (self.enabledRoutes) d[@"enabledRoutes"] = self.enabledRoutes;
    if (self.tags) d[@"tags"] = self.tags;
    d[@"isAuthorized"] = @(self.isAuthorized);
    d[@"isExternal"] = @(self.isExternal);
    if (self.derpRegion) d[@"derpRegion"] = self.derpRegion;
    d[@"latencyMs"] = @(self.latencyMs);
    d[@"sshEnabled"] = @(self.sshEnabled);
    if (self.machineKey) d[@"machineKey"] = self.machineKey;
    if (self.nodeKey) d[@"nodeKey"] = self.nodeKey;
    return d;
}

+ (NSArray *)sampleNodes
{
    NSMutableArray *list = [NSMutableArray array];

    TSNode *n1 = [[TSNode alloc] init];
    n1.nodeId = @"demo-node-1";
    n1.name = @"macbook-pro.tailnet.ts.net";
    n1.hostname = @"macbook-pro";
    n1.user = @"admin";
    n1.os = @"macos";
    n1.clientVersion = @"1.66.4-t64b58e";
    n1.addresses = @[@"100.84.120.14", @"fd7a:115c:a1e0:ab12:4843:cd96:6254:780e"];
    n1.isOnline = YES;
    n1.isAuthorized = YES;
    n1.sshEnabled = YES;
    n1.derpRegion = @"fra";
    n1.latencyMs = 18;
    n1.lastSeen = [NSDate date];
    [list addObject:n1];

    TSNode *n2 = [[TSNode alloc] init];
    n2.nodeId = @"demo-node-2";
    n2.name = @"homelab-gateway.tailnet.ts.net";
    n2.hostname = @"homelab-gateway";
    n2.user = @"admin";
    n2.os = @"linux";
    n2.clientVersion = @"1.66.4";
    n2.addresses = @[@"100.92.45.2", @"fd7a:115c:a1e0:ab12:4843:cd96:6254:7802"];
    n2.isOnline = YES;
    n2.isExitNode = YES;
    n2.isExitNodeOption = YES;
    n2.isSubnetRouter = YES;
    n2.advertisedRoutes = @[@"0.0.0.0/0", @"192.168.1.0/24"];
    n2.enabledRoutes = @[@"0.0.0.0/0", @"192.168.1.0/24"];
    n2.tags = @[@"tag:server", @"tag:gateway"];
    n2.isAuthorized = YES;
    n2.derpRegion = @"fra";
    n2.latencyMs = 12;
    n2.lastSeen = [NSDate date];
    [list addObject:n2];

    TSNode *n3 = [[TSNode alloc] init];
    n3.nodeId = @"demo-node-3";
    n3.name = @"synology-nas.tailnet.ts.net";
    n3.hostname = @"synology-nas";
    n3.user = @"admin";
    n3.os = @"synology";
    n3.clientVersion = @"1.64.0";
    n3.addresses = @[@"100.105.77.88", @"fd7a:115c:a1e0:ab12:4843:cd96:6254:7858"];
    n3.isOnline = YES;
    n3.isAuthorized = YES;
    n3.tags = @[@"tag:storage"];
    n3.derpRegion = @"fra";
    n3.latencyMs = 24;
    n3.lastSeen = [NSDate dateWithTimeIntervalSinceNow:-120];
    [list addObject:n3];

    TSNode *n4 = [[TSNode alloc] init];
    n4.nodeId = @"demo-node-4";
    n4.name = @"thinkpad-work.tailnet.ts.net";
    n4.hostname = @"thinkpad-work";
    n4.user = @"admin";
    n4.os = @"windows";
    n4.clientVersion = @"1.66.2";
    n4.addresses = @[@"100.110.20.15", @"fd7a:115c:a1e0:ab12:4843:cd96:6254:780f"];
    n4.isOnline = NO;
    n4.isAuthorized = YES;
    n4.lastSeen = [NSDate dateWithTimeIntervalSinceNow:-14400];
    [list addObject:n4];

    TSNode *n5 = [[TSNode alloc] init];
    n5.nodeId = @"demo-node-5";
    n5.name = @"ipad-vintage.tailnet.ts.net";
    n5.hostname = @"ipad-vintage";
    n5.user = @"admin";
    n5.os = @"ios";
    n5.clientVersion = @"0.1.0-ios6";
    n5.addresses = @[@"100.120.30.99"];
    n5.isOnline = YES;
    n5.isAuthorized = YES;
    n5.lastSeen = [NSDate date];
    [list addObject:n5];

    return list;
}

@end
