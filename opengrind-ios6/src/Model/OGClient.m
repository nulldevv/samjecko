#import "OGClient.h"
#import "OGCommon.h"
#import "OGAuth.h"
#import "OGGeohash.h"
#import "TNSettings.h"
#import "TNUtils.h"
#import "TNHTTP.h"
#import "OGWebSocket.h"

@interface OGClient () <OGWebSocketDelegate>
@property (nonatomic, strong) OGWebSocket *ws;
@property (nonatomic, strong) NSTimer *pingTimer;
@property (nonatomic) BOOL webSocketConnected;
@property (nonatomic) BOOL shouldReconnectWS;
@property (nonatomic) BOOL wsDeflateDisabled;
@property (nonatomic) NSInteger wsReconnectAttempt;
@property (nonatomic) NSInteger wsRefCounter;

// Demo Mode in-memory state so every UI action works coherently offline
@property (nonatomic, strong) NSMutableArray *demoProfiles;
@property (nonatomic, strong) NSMutableArray *demoConversations;
@property (nonatomic, strong) NSMutableDictionary *demoMessagesByConv;
@property (nonatomic, strong) NSMutableArray *demoTaps;
@property (nonatomic, strong) NSMutableArray *demoViews;
@property (nonatomic, strong) NSMutableArray *demoMyAlbums;
@property (nonatomic, strong) NSMutableArray *demoSharedAlbums;
@property (nonatomic, strong) NSMutableArray *demoRightNowPosts;
@property (nonatomic, strong) OGRightNowPost *demoActiveRightNowPost;
@property (nonatomic, strong) NSMutableArray *demoBlockedProfiles;
@property (nonatomic, strong) NSMutableArray *demoHiddenProfiles;
@property (nonatomic, strong) NSMutableDictionary *demoFavoriteNotes;
@property (nonatomic, strong) NSMutableArray *demoDrawerMedia;
@property (nonatomic, strong) OGAccountPreferences *demoPrefs;
@end

@implementation OGClient

+ (instancetype)shared
{
    static OGClient *instance;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[OGClient alloc] init];
    });
    return instance;
}

- (instancetype)init
{
    if ((self = [super init])) {
        [self buildDemoFixtures];
    }
    return self;
}

#pragma mark - HTTP Helper (with automatic 401 refresh & retry)

- (NSString *)buildURL:(NSString *)path queryParams:(NSDictionary *)params
{
    NSString *base = [TNSettings apiBaseURL];
    if ([base hasSuffix:@"/"] && [path hasPrefix:@"/"]) {
        base = [base substringToIndex:base.length - 1];
    }
    NSString *full = [base stringByAppendingString:path];
    if (params.count > 0) {
        NSArray *keys = [[params allKeys] sortedArrayUsingSelector:@selector(compare:)];
        NSMutableArray *parts = [NSMutableArray arrayWithCapacity:keys.count];
        for (NSString *k in keys) {
            id v = [params objectForKey:k];
            NSString *sv = OGStr(v);
            if (!sv) continue;
            [parts addObject:[NSString stringWithFormat:@"%@=%@", [TNUtils urlEncode:k], [TNUtils urlEncode:sv]]];
        }
        if (parts.count > 0) {
            full = [full stringByAppendingFormat:@"%@%@", ([full rangeOfString:@"?"].location == NSNotFound ? @"?" : @"&"), [parts componentsJoinedByString:@"&"]];
        }
    }
    return full;
}

- (void)requestMethod:(NSString *)method
                 path:(NSString *)path
          queryParams:(NSDictionary *)params
                 body:(id)bodyObject
              rawData:(NSData *)rawData
          contentType:(NSString *)contentType
        requiresAuth:(BOOL)requiresAuth
          allowRetry:(BOOL)allowRetry
          completion:(void (^)(id json, NSInteger status, NSError *error))completion
{
    NSString *url = [self buildURL:path queryParams:params];
    NSData *payload = rawData;
    if (!payload && bodyObject) {
        payload = [TNUtils JSONDataFromObject:bodyObject];
    }

    NSMutableArray *headers = [[[OGAuth shared] orderedGrindrHeadersWithAuth:requiresAuth
                                                               includeAccept:YES] mutableCopy];
    if (payload && contentType.length > 0) {
        [headers addObject:@[@"content-type", contentType]];
    } else if (payload) {
        [headers addObject:@[@"content-type", @"application/json; charset=UTF-8"]];
    }

    [TNHTTP request:method
                url:url
 orderedHeaderPairs:headers
               body:payload
           gzipOnly:YES
    followRedirects:NO
            retries:([method isEqualToString:@"GET"] ? 1 : 0)
         completion:^(NSInteger status, NSData *respBody, NSDictionary *respHeaders, NSError *error) {
             if (status == 401 && requiresAuth && allowRetry && ![TNSettings demoMode]) {
                 OGLog(@"401 on %@ %@, attempting session refresh...", method, path);
                 [[OGAuth shared] refreshSessionWithCompletion:^(BOOL refreshed, NSError *refreshErr) {
                     if (refreshed) {
                         [self requestMethod:method
                                        path:path
                                 queryParams:params
                                        body:bodyObject
                                     rawData:rawData
                                 contentType:contentType
                                requiresAuth:requiresAuth
                                  allowRetry:NO
                                  completion:completion];
                     } else {
                         if (completion) completion(nil, 401, refreshErr ?: OGMakeError(401, @"Session expired"));
                     }
                 }];
                 return;
             }

             id json = respBody.length ? [TNUtils JSONObjectFromData:respBody] : nil;
             NSError *outErr = error;
             if (!outErr && (status < 200 || status >= 300)) {
                 NSDictionary *jd = OGDict(json);
                 NSString *msg = OGStr([jd objectForKey:@"detail"]) ?: OGStr([jd objectForKey:@"message"]);
                 if (!msg.length && respBody.length > 0 && !json) {
                     msg = [[NSString alloc] initWithData:respBody encoding:NSUTF8StringEncoding];
                 }
                 outErr = OGMakeError(status ?: -1, msg.length ? msg : [NSString stringWithFormat:@"HTTP %ld", (long)status]);
             }
             if (completion) completion(json, status, outErr);
         }];
}

- (void)jsonRequest:(NSString *)method path:(NSString *)path body:(id)body completion:(void (^)(id json, NSError *error))completion
{
    [self requestMethod:method
                   path:path
            queryParams:nil
                   body:body
                rawData:nil
            contentType:(body ? @"application/json; charset=UTF-8" : nil)
           requiresAuth:YES
             allowRetry:YES
             completion:^(id json, NSInteger status, NSError *error) {
                 if (completion) completion(json, error);
             }];
}

#pragma mark - WebSocket Realtime

- (NSURL *)webSocketURL
{
    NSURL *base = [NSURL URLWithString:[TNSettings apiBaseURL]];
    NSString *host = base.host.length ? base.host : @"grindr.mobi";
    return [NSURL URLWithString:[NSString stringWithFormat:@"wss://%@/v1/ws", host]];
}

- (void)connectWebSocket
{
    if ([TNSettings demoMode]) {
        self.webSocketConnected = YES;
        OGMain(^{ [[NSNotificationCenter defaultCenter] postNotificationName:OGWebSocketStateNotification object:self]; });
        return;
    }
    if (![OGAuth shared].sessionId.length) return;
    self.shouldReconnectWS = YES;

    if (self.ws && self.ws.isOpen) return;
    [self.pingTimer invalidate];
    self.pingTimer = nil;
    if (self.ws) {
        [self.ws close];
        self.ws = nil;
    }

    NSArray *headers = [[OGAuth shared] orderedGrindrHeadersWithAuth:YES includeAccept:NO];
    self.ws = [[OGWebSocket alloc] initWithURL:[self webSocketURL]
                            orderedHeaderPairs:headers
                                  offerDeflate:!self.wsDeflateDisabled
                                      delegate:self];
    [self.ws open];
}

- (void)disconnectWebSocket
{
    self.shouldReconnectWS = NO;
    [self.pingTimer invalidate];
    self.pingTimer = nil;
    [self.ws close];
    self.ws = nil;
    self.webSocketConnected = NO;
    OGMain(^{ [[NSNotificationCenter defaultCenter] postNotificationName:OGWebSocketStateNotification object:self]; });
}

- (void)onPingTimer:(NSTimer *)t
{
    if (self.ws && self.ws.isOpen) {
        [self.ws sendPing];
    }
}

- (BOOL)sendWSCommand:(NSString *)type payload:(NSDictionary *)payload
{
    if ([TNSettings demoMode]) return YES;
    if (!self.ws || !self.ws.isOpen) return NO;
    self.wsRefCounter++;
    NSDictionary *frame = @{
        @"type": type ?: @"",
        @"ref": [NSString stringWithFormat:@"%ld", (long)self.wsRefCounter],
        @"token": [OGAuth shared].sessionId ?: @"",
        @"payload": payload ?: @{}
    };
    NSData *d = [TNUtils JSONDataFromObject:frame];
    if (!d) return NO;
    NSString *s = [[NSString alloc] initWithData:d encoding:NSUTF8StringEncoding];
    return [self.ws sendText:s];
}

- (void)webSocketDidOpen:(OGWebSocket *)socket
{
    // Match grindr.rs: if server negotiated permessage-deflate, close and reconnect without compression extension
    if (socket.serverNegotiatedDeflate && !self.wsDeflateDisabled) {
        OGLog(@"WS negotiated deflate, reconnecting with offerDeflate=NO");
        self.wsDeflateDisabled = YES;
        [socket close];
        self.ws = nil;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.15 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            if (self.shouldReconnectWS) [self connectWebSocket];
        });
        return;
    }

    self.wsReconnectAttempt = 0;
    self.webSocketConnected = YES;
    [self.pingTimer invalidate];
    self.pingTimer = [NSTimer scheduledTimerWithTimeInterval:10.0 target:self selector:@selector(onPingTimer:) userInfo:nil repeats:YES];
    [[NSNotificationCenter defaultCenter] postNotificationName:OGWebSocketStateNotification object:self];
}

- (void)webSocket:(OGWebSocket *)socket didReceiveText:(NSString *)text
{
    if (!text.length) return;
    id parsed = [TNUtils JSONObjectFromData:[text dataUsingEncoding:NSUTF8StringEncoding]];
    NSDictionary *msg = OGDict(parsed);
    if (!msg) return;

    NSString *type = OGStr([msg objectForKey:@"type"]);
    if ([type isEqualToString:@"ws.v2.connection.established"]) {
        self.webSocketConnected = YES;
        [[NSNotificationCenter defaultCenter] postNotificationName:OGWebSocketStateNotification object:self];
    }

    [[NSNotificationCenter defaultCenter] postNotificationName:OGWebSocketEventNotification object:self userInfo:msg];
    if ([type hasPrefix:@"chat."] || [type rangeOfString:@"conversation"].location != NSNotFound) {
        [[NSNotificationCenter defaultCenter] postNotificationName:OGInboxNeedsRefreshNotification object:self userInfo:msg];
    }
}

- (void)webSocket:(OGWebSocket *)socket didReceiveData:(NSData *)data
{
    // Control/binary frames ignored unless UTF-8 JSON
    if (data.length > 0) {
        NSString *s = [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
        if (s) [self webSocket:socket didReceiveText:s];
    }
}

- (void)webSocket:(OGWebSocket *)socket didCloseWithReason:(NSString *)reason
{
    if (socket != self.ws) return;
    self.webSocketConnected = NO;
    [self.pingTimer invalidate];
    self.pingTimer = nil;
    self.ws = nil;
    [[NSNotificationCenter defaultCenter] postNotificationName:OGWebSocketStateNotification object:self];

    if (self.shouldReconnectWS && ![TNSettings demoMode] && [OGAuth shared].sessionId.length > 0) {
        self.wsReconnectAttempt++;
        NSTimeInterval delay = MIN(15.0, 2.0 * self.wsReconnectAttempt);
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(delay * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            if (self.shouldReconnectWS) [self connectWebSocket];
        });
    }
}

#pragma mark - Grid & Location

- (void)fetchCascadeWithFilters:(OGGridFilters *)filters
                           page:(NSInteger)page
                     completion:(void (^)(NSArray *profiles, NSNumber *nextPage, NSError *error))completion
{
    if ([TNSettings demoMode]) {
        NSMutableArray *filtered = [NSMutableArray array];
        for (OGProfile *p in self.demoProfiles) {
            if (filters.onlineOnly && !p.isOnline) continue;
            if (filters.freshOnly && !p.isNew) continue;
            if (filters.favoritesOnly && !p.isFavorite) continue;
            if (filters.ageMin > 0 && p.age < filters.ageMin) continue;
            if (filters.ageMax > 0 && p.age > filters.ageMax) continue;
            if (filters.positions.count > 0 && ![filters.positions containsObject:@(p.sexualPosition)]) continue;
            [filtered addObject:p];
        }
        NSNumber *next = (page == 0 && !filters.hasActiveFilters) ? nil : nil;
        OGMain(^{ if (completion) completion(filtered, next, nil); });
        return;
    }

    NSString *geo = [[OGAuth shared] currentBrowseGeohash];
    NSDictionary *params = [(filters ?: [[OGGridFilters alloc] init]) cascadeQueryParamsWithGeohash:geo page:page];
    [self requestMethod:@"GET" path:@"/v4/cascade" queryParams:params body:nil rawData:nil contentType:nil requiresAuth:YES allowRetry:YES completion:^(id json, NSInteger status, NSError *error) {
        if (error) {
            if (completion) completion(nil, nil, error);
            return;
        }
        NSDictionary *d = OGDict(json);
        NSArray *items = OGArr([d objectForKey:@"items"]) ?: OGArr([d objectForKey:@"profiles"]);
        NSMutableArray *out = [NSMutableArray arrayWithCapacity:items.count];
        for (id it in items) {
            NSDictionary *itemDict = OGDict(it);
            if (!itemDict) continue;
            OGProfile *p = [OGProfile fromCascadeItem:itemDict];
            if (p.profileId > 0) [out addObject:p];
        }
        id np = [d objectForKey:@"nextPage"];
        NSNumber *nextPage = ([np isKindOfClass:[NSNumber class]]) ? np : nil;
        if (completion) completion(out, nextPage, nil);
    }];
}

- (void)searchProfilesQuery:(NSDictionary *)params completion:(void (^)(NSArray *profiles, NSError *error))completion
{
    if ([TNSettings demoMode]) {
        [self fetchCascadeWithFilters:nil page:0 completion:^(NSArray *profiles, NSNumber *nextPage, NSError *error) {
            if (completion) completion(profiles, error);
        }];
        return;
    }
    [self requestMethod:@"GET" path:@"/v7/search" queryParams:params body:nil rawData:nil contentType:nil requiresAuth:YES allowRetry:YES completion:^(id json, NSInteger status, NSError *error) {
        if (error) {
            if (completion) completion(nil, error);
            return;
        }
        NSDictionary *d = OGDict(json);
        NSArray *arr = OGArr([d objectForKey:@"profiles"]) ?: OGArr([d objectForKey:@"items"]);
        NSMutableArray *out = [NSMutableArray arrayWithCapacity:arr.count];
        for (id item in arr) {
            NSDictionary *pd = OGDict(item);
            if (pd) {
                OGProfile *p = [OGProfile fromCascadeItem:pd];
                if (p.profileId > 0) [out addObject:p];
            }
        }
        if (completion) completion(out, nil);
    }];
}

- (void)searchPlacesNamed:(NSString *)query completion:(void (^)(NSArray *places, NSError *error))completion
{
    NSString *q = [query stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (!q.length) {
        if (completion) completion(@[], nil);
        return;
    }
    if ([TNSettings demoMode]) {
        NSMutableArray *res = [NSMutableArray array];
        OGPlaceResult *p1 = [[OGPlaceResult alloc] init];
        p1.name = q; p1.address = @"Prague, Czechia"; p1.lat = 50.0755; p1.lon = 14.4378;
        OGPlaceResult *p2 = [[OGPlaceResult alloc] init];
        p2.name = @"Berlin Mitte"; p2.address = @"Berlin, Germany"; p2.lat = 52.5200; p2.lon = 13.4050;
        [res addObject:p1]; [res addObject:p2];
        OGMain(^{ if (completion) completion(res, nil); });
        return;
    }

    [self requestMethod:@"GET" path:@"/v3/places/search" queryParams:@{@"placeName": q} body:nil rawData:nil contentType:nil requiresAuth:YES allowRetry:YES completion:^(id json, NSInteger status, NSError *error) {
        if (error) {
            if (completion) completion(nil, error);
            return;
        }
        NSDictionary *d = OGDict(json);
        NSArray *arr = OGArr([d objectForKey:@"places"]) ?: OGArr(json);
        NSMutableArray *out = [NSMutableArray array];
        for (id it in arr) {
            OGPlaceResult *r = [OGPlaceResult fromDict:OGDict(it)];
            if (r) [out addObject:r];
        }
        if (completion) completion(out, nil);
    }];
}

- (void)setLocationLatitude:(double)lat longitude:(double)lon locationName:(NSString *)name completion:(void (^)(NSError *error))completion
{
    [TNSettings setLastLatitude:lat];
    [TNSettings setLastLongitude:lon];
    if (name.length) [TNSettings setLastLocationName:name];
    [TNSettings save];
    [[NSNotificationCenter defaultCenter] postNotificationName:OGLocationDidChangeNotification object:self];

    if ([TNSettings demoMode]) {
        OGMain(^{ if (completion) completion(nil); });
        return;
    }

    NSString *fullGeo = [OGGeohash encodeLatitude:lat longitude:lon];
    NSString *coarse = [OGGeohash coarsenGeohash:fullGeo];
    [self jsonRequest:@"PUT" path:@"/v4/location" body:@{@"geohash": coarse} completion:^(id json, NSError *error) {
        if (completion) completion(error);
    }];
}

- (void)fetchAssignmentsWithCompletion:(void (^)(NSDictionary *assignments, NSError *error))completion
{
    if ([TNSettings demoMode]) {
        OGMain(^{ if (completion) completion(@{@"recaptcha_first_party": @"demo"}, nil); });
        return;
    }
    NSString *url = [[TNSettings apiBaseURL] stringByAppendingString:@"/public/v1/assignments"];
    NSArray *headers = [[OGAuth shared] orderedGrindrHeadersWithAuth:NO
                                                        includeAccept:YES
                                                requireRealDeviceInfo:NO
                                                requireAnonDeviceInfo:YES];
    [TNHTTP request:@"GET" url:url orderedHeaderPairs:headers body:nil gzipOnly:YES followRedirects:NO retries:1 completion:^(NSInteger status, NSData *body, NSDictionary *respHeaders, NSError *error) {
        id json = body.length ? [TNUtils JSONObjectFromData:body] : nil;
        if (completion) completion(OGDict(json), error);
    }];
}

#pragma mark - Profiles & Interactions

- (OGProfile *)demoProfileForId:(long long)pid
{
    if (pid == self.myProfile.profileId) return self.myProfile;
    for (OGProfile *p in self.demoProfiles) {
        if (p.profileId == pid) return p;
    }
    return nil;
}

- (void)fetchProfileWithId:(long long)profileId completion:(void (^)(OGProfile *profile, NSError *error))completion
{
    if ([TNSettings demoMode]) {
        OGProfile *p = [self demoProfileForId:profileId] ?: [self.demoProfiles firstObject];
        OGMain(^{ if (completion) completion(p, nil); });
        return;
    }
    NSString *path = [NSString stringWithFormat:@"/v7/profiles/%lld", profileId];
    [self jsonRequest:@"GET" path:path body:nil completion:^(id json, NSError *error) {
        if (error) {
            if (completion) completion(nil, error);
            return;
        }
        NSDictionary *d = OGDict(json);
        NSArray *arr = OGArr([d objectForKey:@"profiles"]);
        NSDictionary *pd = arr.count ? OGDict([arr objectAtIndex:0]) : d;
        OGProfile *p = [OGProfile fromFullProfileDict:pd];
        if (completion) completion(p, nil);
    }];
}

- (void)fetchProfilesByIds:(NSArray *)profileIds completion:(void (^)(NSArray *profiles, NSError *error))completion
{
    if (!profileIds.count) {
        if (completion) completion(@[], nil);
        return;
    }
    if ([TNSettings demoMode]) {
        NSMutableArray *res = [NSMutableArray array];
        for (NSNumber *n in profileIds) {
            OGProfile *p = [self demoProfileForId:[n longLongValue]];
            if (p) [res addObject:p];
        }
        OGMain(^{ if (completion) completion(res, nil); });
        return;
    }
    NSMutableArray *strIds = [NSMutableArray arrayWithCapacity:profileIds.count];
    for (id v in profileIds) [strIds addObject:[NSString stringWithFormat:@"%lld", [v longLongValue]]];

    [self jsonRequest:@"POST" path:@"/v3/profiles" body:@{@"targetProfileIds": strIds} completion:^(id json, NSError *error) {
        if (error) {
            if (completion) completion(nil, error);
            return;
        }
        NSArray *arr = OGArr([OGDict(json) objectForKey:@"profiles"]);
        NSMutableArray *out = [NSMutableArray arrayWithCapacity:arr.count];
        for (id it in arr) {
            OGProfile *p = [OGProfile fromFullProfileDict:OGDict(it)];
            if (p.profileId > 0) [out addObject:p];
        }
        if (completion) completion(out, nil);
    }];
}

- (void)fetchMyProfileWithCompletion:(void (^)(OGProfile *profile, NSError *error))completion
{
    if ([TNSettings demoMode]) {
        OGMain(^{ if (completion) completion(self.myProfile, nil); });
        return;
    }
    [self jsonRequest:@"GET" path:@"/v4/me/profile" body:nil completion:^(id json, NSError *error) {
        if (error) {
            if (completion) completion(nil, error);
            return;
        }
        NSDictionary *d = OGDict(json);
        NSArray *arr = OGArr([d objectForKey:@"profiles"]);
        NSDictionary *pd = arr.count ? OGDict([arr objectAtIndex:0]) : (OGDict([d objectForKey:@"profile"]) ?: d);
        OGProfile *p = [OGProfile fromFullProfileDict:pd];
        if (!p.profileId && [OGAuth shared].profileId.length) {
            p.profileId = [[OGAuth shared].profileId longLongValue];
        }
        self.myProfile = p;
        [[NSNotificationCenter defaultCenter] postNotificationName:OGProfileUpdatedNotification object:self];
        if (completion) completion(p, nil);
    }];
}

- (void)updateMyProfileFields:(NSDictionary *)fields completion:(void (^)(NSError *error))completion
{
    if ([TNSettings demoMode]) {
        NSString *dn = OGStr([fields objectForKey:@"displayName"]);
        NSString *ab = OGStr([fields objectForKey:@"aboutMe"]);
        if (dn) self.myProfile.displayName = dn;
        if (ab) self.myProfile.aboutMe = ab;
        if ([fields objectForKey:@"age"]) self.myProfile.age = OGInt([fields objectForKey:@"age"]);
        if ([fields objectForKey:@"showAge"]) self.myProfile.showAge = OGBool([fields objectForKey:@"showAge"]);
        if ([fields objectForKey:@"showDistance"]) self.myProfile.showDistance = OGBool([fields objectForKey:@"showDistance"]);
        if ([fields objectForKey:@"sexualPosition"]) self.myProfile.sexualPosition = OGInt([fields objectForKey:@"sexualPosition"]);
        if ([fields objectForKey:@"bodyType"]) self.myProfile.bodyType = OGInt([fields objectForKey:@"bodyType"]);
        if ([fields objectForKey:@"relationshipStatus"]) self.myProfile.relationshipStatus = OGInt([fields objectForKey:@"relationshipStatus"]);
        if ([fields objectForKey:@"ethnicity"]) self.myProfile.ethnicity = OGInt([fields objectForKey:@"ethnicity"]);
        if ([fields objectForKey:@"hivStatus"]) self.myProfile.hivStatus = OGInt([fields objectForKey:@"hivStatus"]);
        if ([fields objectForKey:@"nsfw"]) self.myProfile.acceptNSFWPics = OGInt([fields objectForKey:@"nsfw"]);
        if ([fields objectForKey:@"height"]) self.myProfile.heightCm = OGDbl([fields objectForKey:@"height"]);
        if ([fields objectForKey:@"weight"]) self.myProfile.weightGrams = OGDbl([fields objectForKey:@"weight"]);
        if (OGArr([fields objectForKey:@"lookingFor"])) self.myProfile.lookingFor = OGArr([fields objectForKey:@"lookingFor"]);
        if (OGArr([fields objectForKey:@"grindrTribes"])) self.myProfile.tribes = OGArr([fields objectForKey:@"grindrTribes"]);
        if (OGArr([fields objectForKey:@"meetAt"])) self.myProfile.meetAt = OGArr([fields objectForKey:@"meetAt"]);
        NSDictionary *sn = OGDict([fields objectForKey:@"socialNetworks"]);
        if (sn) {
            if ([sn objectForKey:@"instagram"]) self.myProfile.instagramId = OGStr([OGDict([sn objectForKey:@"instagram"]) objectForKey:@"userId"]);
            if ([sn objectForKey:@"twitter"]) self.myProfile.twitterId = OGStr([OGDict([sn objectForKey:@"twitter"]) objectForKey:@"userId"]);
        }
        [[NSNotificationCenter defaultCenter] postNotificationName:OGProfileUpdatedNotification object:self];
        OGMain(^{ if (completion) completion(nil); });
        return;
    }
    [self jsonRequest:@"PATCH" path:@"/v4/me/profile" body:fields completion:^(id json, NSError *error) {
        if (!error) {
            [self fetchMyProfileWithCompletion:nil];
        }
        if (completion) completion(error);
    }];
}

- (void)recordViewForProfileId:(long long)profileId completion:(void (^)(NSError *error))completion
{
    if ([TNSettings anonymousMode] || [TNSettings demoMode]) {
        if (completion) completion(nil);
        return;
    }
    NSString *path = [NSString stringWithFormat:@"/v5/views/%lld", profileId];
    [self jsonRequest:@"POST" path:path body:@{@"source": @"UNKNOWN", @"foundVia": [NSNull null]} completion:^(id json, NSError *error) {
        if (completion) completion(error);
    }];
}

- (void)setFavorite:(BOOL)favorite forProfileId:(long long)profileId completion:(void (^)(NSError *error))completion
{
    if ([TNSettings demoMode]) {
        OGProfile *p = [self demoProfileForId:profileId];
        p.isFavorite = favorite;
        OGMain(^{ if (completion) completion(nil); });
        return;
    }
    NSString *path = [NSString stringWithFormat:@"/v3/me/favorites/%lld", profileId];
    [self jsonRequest:(favorite ? @"POST" : @"DELETE") path:path body:(favorite ? @{} : nil) completion:^(id json, NSError *error) {
        if (completion) completion(error);
    }];
}

- (void)blockProfileId:(long long)profileId completion:(void (^)(NSError *error))completion
{
    if ([TNSettings demoMode]) {
        OGProfile *p = [self demoProfileForId:profileId];
        if (p) {
            [self.demoProfiles removeObject:p];
            if (![self.demoBlockedProfiles containsObject:p]) [self.demoBlockedProfiles addObject:p];
        }
        OGMain(^{ if (completion) completion(nil); });
        return;
    }
    NSString *path = [NSString stringWithFormat:@"/v3/me/blocks/%lld", profileId];
    [self jsonRequest:@"POST" path:path body:@{} completion:^(id json, NSError *error) {
        if (completion) completion(error);
    }];
}

- (void)hideProfileId:(long long)profileId completion:(void (^)(NSError *error))completion
{
    if ([TNSettings demoMode]) {
        OGProfile *p = [self demoProfileForId:profileId];
        if (p) {
            [self.demoProfiles removeObject:p];
            if (![self.demoHiddenProfiles containsObject:p]) [self.demoHiddenProfiles addObject:p];
        }
        OGMain(^{ if (completion) completion(nil); });
        return;
    }
    NSString *path = [NSString stringWithFormat:@"/v1/me/hides/%lld", profileId];
    [self jsonRequest:@"POST" path:path body:@{} completion:^(id json, NSError *error) {
        if (completion) completion(error);
    }];
}

- (void)sendTapType:(OGTapType)tapType toProfileId:(long long)profileId completion:(void (^)(NSError *error))completion
{
    if ([TNSettings demoMode]) {
        OGProfile *p = [self demoProfileForId:profileId];
        p.tapped = YES;
        p.tapType = tapType;
        OGMain(^{ if (completion) completion(nil); });
        return;
    }
    NSDictionary *body = @{
        @"recipientId": [NSString stringWithFormat:@"%lld", profileId],
        @"tapType": @(tapType)
    };
    [self jsonRequest:@"POST" path:@"/v2/taps/add" body:body completion:^(id json, NSError *error) {
        if (completion) completion(error);
    }];
}

#pragma mark - Inbox & Chat

- (void)fetchInboxPage:(NSInteger)page completion:(void (^)(NSArray *conversations, NSString *nextPageKey, NSError *error))completion
{
    if ([TNSettings demoMode]) {
        OGMain(^{ if (completion) completion([self.demoConversations copy], nil, nil); });
        return;
    }
    NSString *path = [NSString stringWithFormat:@"/v4/inbox?page=%ld", (long)page];
    [self jsonRequest:@"POST" path:path body:@{} completion:^(id json, NSError *error) {
        if (error) {
            if (completion) completion(nil, nil, error);
            return;
        }
        NSDictionary *d = OGDict(json);
        NSArray *entries = OGArr([d objectForKey:@"entries"]) ?: OGArr([d objectForKey:@"conversations"]);
        NSMutableArray *out = [NSMutableArray arrayWithCapacity:entries.count];
        for (id it in entries) {
            OGConversation *c = [OGConversation fromEntryDict:OGDict(it)];
            if (c.conversationId.length > 0) [out addObject:c];
        }
        NSString *nextKey = OGStr([d objectForKey:@"nextPageKey"]);
        if (completion) completion(out, nextKey, nil);
    }];
}

- (void)fetchMessagesForConversationId:(NSString *)conversationId
                               pageKey:(NSString *)pageKey
                            completion:(void (^)(NSArray *messages, OGProfile *peerProfile, NSString *nextPageKey, NSError *error))completion
{
    if ([TNSettings demoMode]) {
        NSArray *msgs = [self.demoMessagesByConv objectForKey:conversationId] ?: @[];
        OGProfile *peer = nil;
        for (OGConversation *c in self.demoConversations) {
            if ([c.conversationId isEqualToString:conversationId]) {
                peer = [self demoProfileForId:c.participantId];
                c.unreadCount = 0;
                break;
            }
        }
        OGMain(^{ if (completion) completion([msgs copy], peer, nil, nil); });
        return;
    }

    NSString *path = [NSString stringWithFormat:@"/v5/chat/conversation/%@/message", [TNUtils urlEncode:conversationId]];
    NSMutableDictionary *q = [NSMutableDictionary dictionaryWithObject:@"true" forKey:@"profile"];
    if (pageKey.length > 0) [q setObject:pageKey forKey:@"pageKey"];

    [self requestMethod:@"GET" path:path queryParams:q body:nil rawData:nil contentType:nil requiresAuth:YES allowRetry:YES completion:^(id json, NSInteger status, NSError *error) {
        if (error) {
            if (completion) completion(nil, nil, nil, error);
            return;
        }
        NSDictionary *d = OGDict(json);
        NSArray *rawMsgs = OGArr([d objectForKey:@"messages"]);
        NSMutableArray *out = [NSMutableArray arrayWithCapacity:rawMsgs.count];
        for (id it in rawMsgs) {
            OGMessage *m = [OGMessage fromDict:OGDict(it)];
            if (m) [out addObject:m];
        }
        // Sort ascending by timestamp so newest messages appear at the bottom of the thread
        [out sortUsingComparator:^NSComparisonResult(OGMessage *a, OGMessage *b) {
            if (a.timestampMs < b.timestampMs) return NSOrderedAscending;
            if (a.timestampMs > b.timestampMs) return NSOrderedDescending;
            return NSOrderedSame;
        }];

        OGProfile *peer = nil;
        NSArray *profiles = OGArr([d objectForKey:@"profiles"]);
        NSDictionary *peerDict = profiles.count ? OGDict([profiles objectAtIndex:0]) : OGDict([d objectForKey:@"profile"]);
        if (peerDict) peer = [OGProfile fromFullProfileDict:peerDict];

        NSString *nextKey = OGStr([d objectForKey:@"nextPageKey"]) ?: OGStr([d objectForKey:@"lastEvaluatedKey"]);
        if (completion) completion(out, peer, nextKey, nil);
    }];
}

- (void)sendMessageType:(NSString *)type
        targetProfileId:(long long)targetId
                   body:(NSDictionary *)body
       replyToMessageId:(NSString *)replyToId
           replyPreview:(NSDictionary *)replyPreview
             completion:(void (^)(OGMessage *message, NSError *error))completion
{
    long long nowMs = (long long)([[NSDate date] timeIntervalSince1970] * 1000.0);
    if ([TNSettings demoMode]) {
        NSString *convId = [NSString stringWithFormat:@"demo-%lld", targetId];
        NSMutableArray *arr = [self.demoMessagesByConv objectForKey:convId];
        if (!arr) {
            arr = [NSMutableArray array];
            [self.demoMessagesByConv setObject:arr forKey:convId];
        }
        OGMessage *m = [[OGMessage alloc] init];
        m.messageId = [NSString stringWithFormat:@"dm-%lld", nowMs];
        m.conversationId = convId;
        m.senderId = self.myProfile.profileId ?: 9990001;
        m.timestampMs = nowMs;
        m.type = type ?: @"Text";
        m.body = body;
        m.replyPreview = replyPreview;
        [arr addObject:m];

        for (OGConversation *c in self.demoConversations) {
            if (c.participantId == targetId) {
                c.previewText = [m displaySummary];
                c.lastActivityTimestampMs = nowMs;
                break;
            }
        }
        OGMain(^{ if (completion) completion(m, nil); });
        return;
    }

    if (replyToId.length > 0 && self.webSocketConnected) {
        NSMutableDictionary *wsPayload = [NSMutableDictionary dictionaryWithObjectsAndKeys:
                                          [NSString stringWithFormat:@"%lld", targetId], @"targetProfileId",
                                          type ?: @"Text", @"type",
                                          body ?: @{}, @"body",
                                          replyToId, @"replyToMessageId",
                                          nil];
        if ([self sendWSCommand:@"chat.v1.message.send" payload:wsPayload]) {
            OGMessage *opt = [[OGMessage alloc] init];
            opt.messageId = [NSString stringWithFormat:@"local-%lld", nowMs];
            opt.senderId = [[OGAuth shared].profileId longLongValue];
            opt.timestampMs = nowMs;
            opt.type = type ?: @"Text";
            opt.body = body;
            opt.replyPreview = replyPreview;
            if (completion) completion(opt, nil);
            return;
        }
    }

    NSMutableDictionary *reqBody = [NSMutableDictionary dictionaryWithObjectsAndKeys:
                                    type ?: @"Text", @"type",
                                    @{@"type": @"Direct", @"targetId": [NSString stringWithFormat:@"%lld", targetId]}, @"target",
                                    body ?: @{}, @"body",
                                    nil];
    if (replyToId.length > 0) {
        [reqBody setObject:replyToId forKey:@"replyToMessageId"];
    }

    [self jsonRequest:@"POST" path:@"/v4/chat/message/send" body:reqBody completion:^(id json, NSError *error) {
        if (error) {
            if (completion) completion(nil, error);
            return;
        }
        OGMessage *m = [OGMessage fromDict:OGDict(json)];
        if (!m) {
            m = [[OGMessage alloc] init];
            m.messageId = [NSString stringWithFormat:@"local-%lld", nowMs];
            m.senderId = [[OGAuth shared].profileId longLongValue];
            m.timestampMs = nowMs;
            m.type = type ?: @"Text";
            m.body = body;
            m.replyPreview = replyPreview;
        }
        if (completion) completion(m, nil);
    }];
}

- (void)markConversationRead:(NSString *)conversationId upToMessageId:(NSString *)messageId
{
    if ([TNSettings demoMode] || !conversationId.length || !messageId.length) return;
    NSString *path = [NSString stringWithFormat:@"/v4/chat/conversation/%@/read/%@",
                      [TNUtils urlEncode:conversationId], [TNUtils urlEncode:messageId]];
    [self jsonRequest:@"POST" path:path body:@{} completion:nil];
}

- (void)sendTypingStatusToProfileId:(long long)targetId
{
    if ([TNSettings demoMode] || targetId <= 0) return;
    if (self.webSocketConnected) {
        [self sendWSCommand:@"chat.v1.typing.sent" payload:@{@"targetProfileId": [NSString stringWithFormat:@"%lld", targetId]}];
        return;
    }
    [self jsonRequest:@"POST" path:@"/v4/chatstatus/typing" body:@{@"targetProfileId": [NSString stringWithFormat:@"%lld", targetId]} completion:nil];
}

- (void)reactToMessageId:(NSString *)messageId
          inConversation:(NSString *)conversationId
            reactionType:(NSInteger)reactionType
              completion:(void (^)(NSError *error))completion
{
    if ([TNSettings demoMode]) {
        NSArray *msgs = [self.demoMessagesByConv objectForKey:conversationId];
        for (OGMessage *m in msgs) {
            if ([m.messageId isEqualToString:messageId]) {
                NSMutableArray *r = [m.reactions mutableCopy] ?: [NSMutableArray array];
                [r addObject:@{@"profileId": @(9990001), @"reactionType": @(reactionType ?: 1)}];
                m.reactions = r;
            }
        }
        OGMain(^{ if (completion) completion(nil); });
        return;
    }
    NSDictionary *body = @{
        @"conversationId": conversationId ?: @"",
        @"messageId": messageId ?: @"",
        @"reactionType": @(reactionType ?: 1)
    };
    [self jsonRequest:@"POST" path:@"/v4/chat/message/reaction" body:body completion:^(id json, NSError *error) {
        if (completion) completion(error);
    }];
}

- (void)unsendMessageId:(NSString *)messageId
         inConversation:(NSString *)conversationId
             completion:(void (^)(NSError *error))completion
{
    if ([TNSettings demoMode]) {
        NSArray *msgs = [self.demoMessagesByConv objectForKey:conversationId];
        for (OGMessage *m in msgs) {
            if ([m.messageId isEqualToString:messageId]) m.unsent = YES;
        }
        OGMain(^{ if (completion) completion(nil); });
        return;
    }
    [self jsonRequest:@"POST" path:@"/v4/chat/message/unsend" body:@{@"conversationId": conversationId ?: @"", @"messageId": messageId ?: @""} completion:^(id json, NSError *error) {
        if (completion) completion(error);
    }];
}

- (void)deleteMessageId:(NSString *)messageId
         inConversation:(NSString *)conversationId
             completion:(void (^)(NSError *error))completion
{
    if ([TNSettings demoMode]) {
        NSMutableArray *msgs = [self.demoMessagesByConv objectForKey:conversationId];
        for (NSInteger i = msgs.count - 1; i >= 0; i--) {
            OGMessage *m = [msgs objectAtIndex:i];
            if ([m.messageId isEqualToString:messageId]) [msgs removeObjectAtIndex:i];
        }
        OGMain(^{ if (completion) completion(nil); });
        return;
    }
    [self jsonRequest:@"POST" path:@"/v4/chat/message/delete" body:@{@"conversationId": conversationId ?: @"", @"messageId": messageId ?: @""} completion:^(id json, NSError *error) {
        if (completion) completion(error);
    }];
}

- (void)deleteConversationId:(NSString *)conversationId completion:(void (^)(NSError *error))completion
{
    if ([TNSettings demoMode]) {
        for (NSInteger i = self.demoConversations.count - 1; i >= 0; i--) {
            OGConversation *c = [self.demoConversations objectAtIndex:i];
            if ([c.conversationId isEqualToString:conversationId]) [self.demoConversations removeObjectAtIndex:i];
        }
        OGMain(^{ if (completion) completion(nil); });
        return;
    }
    NSString *path = [NSString stringWithFormat:@"/v4/chat/conversation/%@", [TNUtils urlEncode:conversationId]];
    [self jsonRequest:@"DELETE" path:path body:nil completion:^(id json, NSError *error) {
        if (completion) completion(error);
    }];
}

- (void)setConversationId:(NSString *)conversationId pinned:(BOOL)pinned completion:(void (^)(NSError *error))completion
{
    if ([TNSettings demoMode]) {
        for (OGConversation *c in self.demoConversations) {
            if ([c.conversationId isEqualToString:conversationId]) c.pinned = pinned;
        }
        OGMain(^{ if (completion) completion(nil); });
        return;
    }
    NSString *path = [NSString stringWithFormat:@"/v4/chat/conversation/%@/%@",
                      [TNUtils urlEncode:conversationId], (pinned ? @"pin" : @"unpin")];
    [self jsonRequest:@"POST" path:path body:@{} completion:^(id json, NSError *error) {
        if (completion) completion(error);
    }];
}

- (void)setConversationId:(NSString *)conversationId muted:(BOOL)muted completion:(void (^)(NSError *error))completion
{
    if ([TNSettings demoMode]) {
        for (OGConversation *c in self.demoConversations) {
            if ([c.conversationId isEqualToString:conversationId]) c.muted = muted;
        }
        OGMain(^{ if (completion) completion(nil); });
        return;
    }
    NSString *path = [NSString stringWithFormat:@"/v1/push/conversation/%@/%@",
                      [TNUtils urlEncode:conversationId], (muted ? @"mute" : @"unmute")];
    [self jsonRequest:@"POST" path:path body:@{} completion:^(id json, NSError *error) {
        if (completion) completion(error);
    }];
}

#pragma mark - Taps & Views

- (void)fetchReceivedTapsWithCompletion:(void (^)(NSArray *items, NSError *error))completion
{
    if ([TNSettings demoMode]) {
        OGMain(^{ if (completion) completion([self.demoTaps copy], nil); });
        return;
    }
    [self jsonRequest:@"GET" path:@"/v2/taps/received" body:nil completion:^(id json, NSError *error) {
        if (error) {
            if (completion) completion(nil, error);
            return;
        }
        NSArray *arr = OGArr([OGDict(json) objectForKey:@"taps"]) ?: OGArr(json);
        NSMutableArray *out = [NSMutableArray array];
        for (id it in arr) {
            OGTapItem *t = [OGTapItem fromTapDict:OGDict(it)];
            if (t.profileId > 0) [out addObject:t];
        }
        if (completion) completion(out, nil);
    }];
}

- (void)fetchViewedMeWithCompletion:(void (^)(NSArray *items, NSError *error))completion
{
    if ([TNSettings demoMode]) {
        OGMain(^{ if (completion) completion([self.demoViews copy], nil); });
        return;
    }
    [self jsonRequest:@"GET" path:@"/v7/views/list" body:nil completion:^(id json, NSError *error) {
        if (error) {
            if (completion) completion(nil, error);
            return;
        }
        NSDictionary *d = OGDict(json);
        NSArray *arr = OGArr([d objectForKey:@"viewers"]) ?: (OGArr([d objectForKey:@"items"]) ?: OGArr([d objectForKey:@"profiles"]));
        NSMutableArray *out = [NSMutableArray array];
        for (id it in arr) {
            OGTapItem *v = [OGTapItem fromViewerDict:OGDict(it)];
            if (v.profileId > 0) [out addObject:v];
        }
        if (completion) completion(out, nil);
    }];
}

#pragma mark - Albums & Uploads

- (void)fetchMyAlbumsWithCompletion:(void (^)(NSArray *albums, NSError *error))completion
{
    if ([TNSettings demoMode]) {
        OGMain(^{ if (completion) completion([self.demoMyAlbums copy], nil); });
        return;
    }
    [self jsonRequest:@"GET" path:@"/v1/albums" body:nil completion:^(id json, NSError *error) {
        if (error) {
            if (completion) completion(nil, error);
            return;
        }
        NSArray *arr = OGArr([OGDict(json) objectForKey:@"albums"]) ?: OGArr(json);
        NSMutableArray *out = [NSMutableArray array];
        for (id it in arr) {
            OGAlbum *a = [OGAlbum fromMyAlbumDict:OGDict(it)];
            if (a.albumId > 0) [out addObject:a];
        }
        if (completion) completion(out, nil);
    }];
}

- (void)fetchSharedAlbumsWithCompletion:(void (^)(NSArray *albums, NSError *error))completion
{
    if ([TNSettings demoMode]) {
        OGMain(^{ if (completion) completion([self.demoSharedAlbums copy], nil); });
        return;
    }
    [self jsonRequest:@"POST" path:@"/v3/pressie-albums/feed" body:@{} completion:^(id json, NSError *error) {
        if (error) {
            if (completion) completion(nil, error);
            return;
        }
        NSArray *arr = OGArr([OGDict(json) objectForKey:@"albums"]) ?: OGArr([OGDict(json) objectForKey:@"items"]) ?: OGArr(json);
        NSMutableArray *out = [NSMutableArray array];
        for (id it in arr) {
            OGAlbum *a = [OGAlbum fromSharedAlbumDict:OGDict(it)];
            if (a.albumId > 0) [out addObject:a];
        }
        if (completion) completion(out, nil);
    }];
}

- (void)fetchAlbumDetail:(long long)albumId completion:(void (^)(OGAlbum *album, NSError *error))completion
{
    if ([TNSettings demoMode]) {
        for (OGAlbum *a in self.demoMyAlbums) {
            if (a.albumId == albumId) { OGMain(^{ if (completion) completion(a, nil); }); return; }
        }
        for (OGAlbum *a in self.demoSharedAlbums) {
            if (a.albumId == albumId) { OGMain(^{ if (completion) completion(a, nil); }); return; }
        }
        OGMain(^{ if (completion) completion(nil, OGMakeError(404, @"Album not found")); });
        return;
    }
    NSString *path = [NSString stringWithFormat:@"/v2/albums/%lld", albumId];
    [self jsonRequest:@"GET" path:path body:nil completion:^(id json, NSError *error) {
        if (error) {
            if (completion) completion(nil, error);
            return;
        }
        NSDictionary *d = OGDict(json);
        OGAlbum *a = OGInt([d objectForKey:@"sharedBy"]) > 0 ? [OGAlbum fromSharedAlbumDict:d] : [OGAlbum fromMyAlbumDict:d];
        if (completion) completion(a, nil);
    }];
}

- (void)createAlbumNamed:(NSString *)name completion:(void (^)(OGAlbum *album, NSError *error))completion
{
    if ([TNSettings demoMode]) {
        OGAlbum *a = [[OGAlbum alloc] init];
        a.albumId = (long long)[[NSDate date] timeIntervalSince1970];
        a.albumName = name.length ? name : @"Untitled Album";
        a.isMine = YES;
        a.albumViewable = YES;
        a.contents = @[];
        [self.demoMyAlbums addObject:a];
        OGMain(^{ if (completion) completion(a, nil); });
        return;
    }
    [self jsonRequest:@"POST" path:@"/v2/albums" body:@{@"albumName": name ?: @"Album"} completion:^(id json, NSError *error) {
        if (error) {
            if (completion) completion(nil, error);
            return;
        }
        OGAlbum *a = [OGAlbum fromMyAlbumDict:OGDict(json)];
        if (completion) completion(a, nil);
    }];
}

- (void)deleteAlbumId:(long long)albumId completion:(void (^)(NSError *error))completion
{
    if ([TNSettings demoMode]) {
        for (NSInteger i = self.demoMyAlbums.count - 1; i >= 0; i--) {
            if (((OGAlbum *)[self.demoMyAlbums objectAtIndex:i]).albumId == albumId) {
                [self.demoMyAlbums removeObjectAtIndex:i];
            }
        }
        OGMain(^{ if (completion) completion(nil); });
        return;
    }
    NSString *path = [NSString stringWithFormat:@"/v1/albums/%lld", albumId];
    [self jsonRequest:@"DELETE" path:path body:nil completion:^(id json, NSError *error) {
        if (completion) completion(error);
    }];
}

- (void)shareAlbumId:(long long)albumId withProfileId:(long long)profileId completion:(void (^)(NSError *error))completion
{
    if ([TNSettings demoMode]) {
        for (OGAlbum *a in self.demoMyAlbums) {
            if (a.albumId == albumId) a.sharedCount++;
        }
        OGMain(^{ if (completion) completion(nil); });
        return;
    }
    NSString *path = [NSString stringWithFormat:@"/v4/albums/%lld/shares", albumId];
    NSDictionary *body = @{
        @"profiles": @[
            @{@"profileId": @(profileId), @"expirationType": @"INDEFINITE"}
        ]
    };
    [self jsonRequest:@"POST" path:path body:body completion:^(id json, NSError *error) {
        if (completion) completion(error);
    }];
}

- (void)renameAlbumId:(long long)albumId name:(NSString *)name completion:(void (^)(NSError *error))completion
{
    if ([TNSettings demoMode]) {
        for (OGAlbum *a in self.demoMyAlbums) {
            if (a.albumId == albumId && name.length) a.albumName = name;
        }
        OGMain(^{ if (completion) completion(nil); });
        return;
    }
    NSString *path = [NSString stringWithFormat:@"/v2/albums/%lld", albumId];
    [self jsonRequest:@"PUT" path:path body:@{@"albumName": name ?: @""} completion:^(id json, NSError *error) {
        if (completion) completion(error);
    }];
}

- (void)unshareAlbumId:(long long)albumId fromProfileId:(long long)profileId completion:(void (^)(NSError *error))completion
{
    if ([TNSettings demoMode]) {
        for (OGAlbum *a in self.demoMyAlbums) {
            if (a.albumId == albumId && a.sharedCount > 0) a.sharedCount--;
        }
        OGMain(^{ if (completion) completion(nil); });
        return;
    }
    uint8_t u[16];
    for (int i = 0; i < 16; i++) u[i] = (uint8_t)arc4random_uniform(256);
    u[6] = (u[6] & 0x0F) | 0x40;
    u[8] = (u[8] & 0x3F) | 0x80;
    NSString *shareUuid = [NSString stringWithFormat:@"%02x%02x%02x%02x-%02x%02x-%02x%02x-%02x%02x-%02x%02x%02x%02x%02x%02x",
                           u[0], u[1], u[2], u[3], u[4], u[5], u[6], u[7],
                           u[8], u[9], u[10], u[11], u[12], u[13], u[14], u[15]];
    NSString *path = [NSString stringWithFormat:@"/v1/albums/%lld/unshares", albumId];
    [self jsonRequest:@"PUT" path:path body:@{@"profiles": @[@{@"profileId": @(profileId), @"shareId": shareUuid}]} completion:^(id json, NSError *error) {
        if (completion) completion(error);
    }];
}

- (void)deleteAlbumId:(long long)albumId contentId:(long long)contentId completion:(void (^)(NSError *error))completion
{
    if ([TNSettings demoMode]) {
        for (OGAlbum *a in self.demoMyAlbums) {
            if (a.albumId == albumId) {
                NSMutableArray *arr = [a.contents mutableCopy] ?: [NSMutableArray array];
                for (NSInteger i = arr.count - 1; i >= 0; i--) {
                    if (((OGAlbumContent *)[arr objectAtIndex:i]).contentId == contentId) [arr removeObjectAtIndex:i];
                }
                a.contents = arr;
                a.imageCount = (NSInteger)arr.count;
            }
        }
        OGMain(^{ if (completion) completion(nil); });
        return;
    }
    NSString *path = [NSString stringWithFormat:@"/v1/albums/%lld/content/%lld", albumId, contentId];
    [self jsonRequest:@"DELETE" path:path body:nil completion:^(id json, NSError *error) {
        if (completion) completion(error);
    }];
}

- (void)addDrawerMediaId:(long long)mediaId toAlbumId:(long long)albumId completion:(void (^)(NSError *error))completion
{
    if ([TNSettings demoMode]) {
        OGDrawerMedia *found = nil;
        for (OGDrawerMedia *d in self.demoDrawerMedia) {
            if (d.mediaId == mediaId) { found = d; break; }
        }
        for (OGAlbum *a in self.demoMyAlbums) {
            if (a.albumId == albumId && found) {
                OGAlbumContent *c = [[OGAlbumContent alloc] init];
                c.contentId = found.mediaId;
                c.contentType = found.contentType;
                c.thumbUrl = found.url;
                c.fullUrl = found.url;
                NSMutableArray *arr = [a.contents mutableCopy] ?: [NSMutableArray array];
                [arr addObject:c];
                a.contents = arr;
                a.imageCount = (NSInteger)arr.count;
            }
        }
        OGMain(^{ if (completion) completion(nil); });
        return;
    }
    NSString *path = [NSString stringWithFormat:@"/v1/albums/%lld/content/chat/list-by-id?isFresh=false", albumId];
    [self jsonRequest:@"POST" path:path body:@{@"ids": @[@(mediaId)]} completion:^(id json, NSError *error) {
        if (completion) completion(error);
    }];
}

- (void)uploadChatPhotoData:(NSData *)jpegData
                 completion:(void (^)(NSString *mediaId, NSString *mediaHash, NSString *url, NSError *error))completion
{
    if ([TNSettings demoMode]) {
        OGMain(^{ if (completion) completion(@"demo-media-1", @"demo-hash-1", @"demo://avatar/9/PH", nil); });
        return;
    }
    [self requestMethod:@"POST"
                   path:@"/v5/chat/media/upload"
            queryParams:@{@"takenOnGrindr": @"false"}
                   body:nil
                rawData:jpegData
            contentType:@"image/jpeg"
           requiresAuth:YES
             allowRetry:YES
             completion:^(id json, NSInteger status, NSError *error) {
                 if (error) {
                     if (completion) completion(nil, nil, nil, error);
                     return;
                 }
                 NSDictionary *d = OGDict(json);
                 NSString *mid = OGStr([d objectForKey:@"mediaId"]);
                 NSString *mh = OGStr([d objectForKey:@"mediaHash"]);
                 NSString *url = OGStr([d objectForKey:@"url"]);
                 if (completion) completion(mid, mh, url, nil);
             }];
}

- (void)uploadProfilePhotoData:(NSData *)jpegData
                         width:(NSInteger)width
                        height:(NSInteger)height
                    completion:(void (^)(NSString *mediaHash, NSError *error))completion
{
    if ([TNSettings demoMode]) {
        OGMain(^{ if (completion) completion(@"demo-profile-hash", nil); });
        return;
    }
    NSInteger side = MIN(width, height);
    NSString *coords = [NSString stringWithFormat:@"0,0,%ld,%ld", (long)side, (long)side];
    [self requestMethod:@"POST"
                   path:@"/v4/media/upload"
            queryParams:@{@"thumbCoords": coords, @"takenOnGrindr": @"false"}
                   body:nil
                rawData:jpegData
            contentType:@"image/jpeg"
           requiresAuth:YES
             allowRetry:YES
             completion:^(id json, NSInteger status, NSError *error) {
                 if (error) {
                     if (completion) completion(nil, error);
                     return;
                 }
                 NSDictionary *d = OGDict(json);
                 NSArray *sizes = OGArr([d objectForKey:@"imageSizes"]);
                 NSDictionary *first = sizes.count ? OGDict([sizes objectAtIndex:0]) : nil;
                 NSString *mh = OGStr([first objectForKey:@"mediaHash"]) ?: OGStr([d objectForKey:@"mediaHash"]);
                 if (completion) completion(mh, nil);
             }];
}

- (void)updateProfilePhotosPrimary:(NSString *)primaryHash secondary:(NSArray *)secondaryHashes completion:(void (^)(NSError *error))completion
{
    if ([TNSettings demoMode]) {
        OGMain(^{ if (completion) completion(nil); });
        return;
    }
    NSDictionary *body = @{
        @"primaryImageHash": primaryHash ?: @"",
        @"secondaryImageHashes": secondaryHashes ?: @[]
    };
    [self jsonRequest:@"PUT" path:@"/v3/me/profile/images" body:body completion:^(id json, NSError *error) {
        if (completion) completion(error);
    }];
}

#pragma mark - Right Now Feed & Posts

- (void)fetchRightNowFeedSort:(NSString *)sort
                  hostingOnly:(BOOL)hostingOnly
                   completion:(void (^)(NSArray *posts, NSInteger viewerCount, NSError *error))completion
{
    if ([TNSettings demoMode]) {
        NSMutableArray *res = [NSMutableArray array];
        for (OGRightNowPost *p in self.demoRightNowPosts) {
            if (hostingOnly && !p.hosting) continue;
            [res addObject:p];
        }
        if ([sort isEqualToString:@"NEWEST"]) {
            [res sortUsingComparator:^NSComparisonResult(OGRightNowPost *a, OGRightNowPost *b) {
                if (a.postedMs > b.postedMs) return NSOrderedAscending;
                if (a.postedMs < b.postedMs) return NSOrderedDescending;
                return NSOrderedSame;
            }];
        }
        OGMain(^{ if (completion) completion(res, 18, nil); });
        return;
    }

    NSMutableDictionary *q = [NSMutableDictionary dictionary];
    if (sort.length) [q setObject:sort forKey:@"sort"];
    if (hostingOnly) [q setObject:@"true" forKey:@"hosting"];

    void (^parseBlock)(id, NSError *) = ^(id json, NSError *err) {
        if (err) {
            if (completion) completion(nil, 0, err);
            return;
        }
        NSDictionary *d = OGDict(json);
        NSArray *items = OGArr([d objectForKey:@"items"]);
        NSMutableArray *posts = [NSMutableArray array];
        for (id it in items) {
            OGRightNowPost *p = [OGRightNowPost fromFeedItem:OGDict(it)];
            if (p) [posts addObject:p];
        }
        NSInteger viewers = OGInt([d objectForKey:@"viewerCount"]);
        if (completion) completion(posts, viewers, nil);
    };

    [self requestMethod:@"GET" path:@"/v6/rightnow/feed" queryParams:q body:nil rawData:nil contentType:nil requiresAuth:YES allowRetry:YES completion:^(id json, NSInteger status, NSError *error) {
        if (status == 404 || status == 400) {
            [self requestMethod:@"GET" path:@"/v4/rightnow/feed" queryParams:q body:nil rawData:nil contentType:nil requiresAuth:YES allowRetry:YES completion:^(id j2, NSInteger s2, NSError *e2) {
                parseBlock(j2, e2);
            }];
            return;
        }
        parseBlock(json, error);
    }];
}

- (void)fetchActiveRightNowPostWithCompletion:(void (^)(OGRightNowPost *post, NSError *error))completion
{
    if ([TNSettings demoMode]) {
        OGMain(^{ if (completion) completion(self.demoActiveRightNowPost, nil); });
        return;
    }
    [self jsonRequest:@"GET" path:@"/v3/rightnow/active-post" body:nil completion:^(id json, NSError *error) {
        if (error) {
            if (completion) completion(nil, error);
            return;
        }
        OGRightNowPost *p = [OGRightNowPost fromPostDetailsDict:OGDict(json)];
        if (completion) completion(p, nil);
    }];
}

- (void)fetchProfileRightNowPost:(long long)profileId completion:(void (^)(OGRightNowPost *post, NSError *error))completion
{
    if ([TNSettings demoMode]) {
        OGRightNowPost *found = nil;
        for (OGRightNowPost *p in self.demoRightNowPosts) {
            if (p.profileId == profileId) { found = p; break; }
        }
        OGMain(^{ if (completion) completion(found, nil); });
        return;
    }
    NSString *path = [NSString stringWithFormat:@"/v3/rightnow/profiles/%lld", profileId];
    [self jsonRequest:@"GET" path:path body:nil completion:^(id json, NSError *error) {
        if (error) {
            if (completion) completion(nil, error);
            return;
        }
        OGRightNowPost *p = [OGRightNowPost fromPostDetailsDict:OGDict(json)];
        if (completion) completion(p, nil);
    }];
}

- (void)createRightNowPostText:(NSString *)text hosting:(BOOL)hosting shareLocation:(NSString *)shareLocation completion:(void (^)(OGRightNowPost *post, NSError *error))completion
{
    if ([TNSettings demoMode]) {
        long long nowMs = (long long)([[NSDate date] timeIntervalSince1970] * 1000.0);
        OGRightNowPost *p = [[OGRightNowPost alloc] init];
        p.postId = 90010;
        p.profileId = self.myProfile.profileId ?: 9990001;
        p.displayName = self.myProfile.displayName ?: @"You";
        p.mediaHash = self.myProfile.primaryImageURL;
        p.text = text ?: @"";
        p.hosting = hosting;
        p.postedMs = nowMs;
        p.expirationMs = nowMs + 3600000;
        p.postStatus = @"ACTIVE";
        p.isOnline = YES;
        self.demoActiveRightNowPost = p;
        [self.demoRightNowPosts insertObject:p atIndex:0];
        OGMain(^{ if (completion) completion(p, nil); });
        return;
    }
    NSDictionary *body = @{
        @"text": text ?: @"",
        @"shareLocation": shareLocation.length ? shareLocation : @"APPROXIMATE",
        @"media": @[],
        @"hosting": @(hosting)
    };
    [self jsonRequest:@"POST" path:@"/v3/rightnow/posts" body:body completion:^(id json, NSError *error) {
        if (error) {
            if (completion) completion(nil, error);
            return;
        }
        OGRightNowPost *p = [OGRightNowPost fromPostDetailsDict:OGDict(json)];
        if (completion) completion(p, nil);
    }];
}

- (void)updateRightNowPostId:(long long)postId text:(NSString *)text hosting:(BOOL)hosting completion:(void (^)(NSError *error))completion
{
    if ([TNSettings demoMode]) {
        if (self.demoActiveRightNowPost && self.demoActiveRightNowPost.postId == postId) {
            self.demoActiveRightNowPost.text = text ?: @"";
            self.demoActiveRightNowPost.hosting = hosting;
        }
        OGMain(^{ if (completion) completion(nil); });
        return;
    }
    NSString *path = [NSString stringWithFormat:@"/v4/rightnow/posts/%lld", postId];
    [self jsonRequest:@"PATCH" path:path body:@{@"text": text ?: @"", @"hosting": @(hosting)} completion:^(id json, NSError *error) {
        if (completion) completion(error);
    }];
}

- (void)endRightNowPostId:(long long)postId completion:(void (^)(NSError *error))completion
{
    if ([TNSettings demoMode]) {
        if (self.demoActiveRightNowPost && self.demoActiveRightNowPost.postId == postId) {
            [self.demoRightNowPosts removeObject:self.demoActiveRightNowPost];
            self.demoActiveRightNowPost = nil;
        }
        OGMain(^{ if (completion) completion(nil); });
        return;
    }
    NSString *path = [NSString stringWithFormat:@"/v1/rightnow/posts/%lld/settings", postId];
    [self jsonRequest:@"PATCH" path:path body:@{@"hidden": @YES} completion:^(id json, NSError *error) {
        if (completion) completion(error);
    }];
}

#pragma mark - Blocked & Hidden Lists

- (void)resolveProfileIds:(NSArray *)ids completion:(void (^)(NSArray *profiles))completion
{
    if (!ids.count) {
        if (completion) completion(@[]);
        return;
    }
    [self fetchProfilesByIds:ids completion:^(NSArray *profiles, NSError *error) {
        NSMutableDictionary *byId = [NSMutableDictionary dictionary];
        for (OGProfile *p in profiles) {
            [byId setObject:p forKey:@(p.profileId)];
        }
        NSMutableArray *merged = [NSMutableArray arrayWithCapacity:ids.count];
        for (NSNumber *pidNum in ids) {
            OGProfile *p = [byId objectForKey:pidNum];
            if (!p) {
                p = [[OGProfile alloc] init];
                p.profileId = [pidNum longLongValue];
                p.displayName = [NSString stringWithFormat:@"ID %lld", p.profileId];
            }
            [merged addObject:p];
        }
        if (completion) completion(merged);
    }];
}

- (void)fetchBlockedProfilesWithCompletion:(void (^)(NSArray *profiles, NSError *error))completion
{
    if ([TNSettings demoMode]) {
        OGMain(^{ if (completion) completion([self.demoBlockedProfiles copy], nil); });
        return;
    }
    [self jsonRequest:@"GET" path:@"/v3.1/me/blocks" body:nil completion:^(id json, NSError *error) {
        if (error) {
            if (completion) completion(nil, error);
            return;
        }
        NSArray *arr = OGArr([OGDict(json) objectForKey:@"blocking"]);
        NSMutableArray *ids = [NSMutableArray array];
        for (NSDictionary *d in arr) {
            long long pid = OGInt([OGDict(d) objectForKey:@"profileId"]);
            if (!pid) pid = [[OGDict(d) objectForKey:@"profileId"] longLongValue];
            if (pid > 0) [ids addObject:@(pid)];
        }
        [self resolveProfileIds:ids completion:^(NSArray *profiles) {
            if (completion) completion(profiles, nil);
        }];
    }];
}

- (void)unblockProfileId:(long long)profileId completion:(void (^)(NSError *error))completion
{
    if ([TNSettings demoMode]) {
        for (NSInteger i = self.demoBlockedProfiles.count - 1; i >= 0; i--) {
            OGProfile *p = [self.demoBlockedProfiles objectAtIndex:i];
            if (p.profileId == profileId) {
                [self.demoBlockedProfiles removeObjectAtIndex:i];
                if (![self.demoProfiles containsObject:p]) [self.demoProfiles addObject:p];
            }
        }
        OGMain(^{ if (completion) completion(nil); });
        return;
    }
    NSString *path = [NSString stringWithFormat:@"/v3/me/blocks/%lld", profileId];
    [self jsonRequest:@"DELETE" path:path body:nil completion:^(id json, NSError *error) {
        if (completion) completion(error);
    }];
}

- (void)fetchHiddenProfilesWithCompletion:(void (^)(NSArray *profiles, NSError *error))completion
{
    if ([TNSettings demoMode]) {
        OGMain(^{ if (completion) completion([self.demoHiddenProfiles copy], nil); });
        return;
    }
    [self jsonRequest:@"GET" path:@"/v1/hides" body:nil completion:^(id json, NSError *error) {
        if (error) {
            if (completion) completion(nil, error);
            return;
        }
        NSArray *arr = OGArr([OGDict(json) objectForKey:@"hides"]);
        NSMutableArray *ids = [NSMutableArray array];
        for (NSDictionary *d in arr) {
            long long pid = [[OGDict(d) objectForKey:@"profileId"] longLongValue];
            if (pid > 0) [ids addObject:@(pid)];
        }
        [self resolveProfileIds:ids completion:^(NSArray *profiles) {
            if (completion) completion(profiles, nil);
        }];
    }];
}

- (void)unhideProfileId:(long long)profileId completion:(void (^)(NSError *error))completion
{
    if ([TNSettings demoMode]) {
        for (NSInteger i = self.demoHiddenProfiles.count - 1; i >= 0; i--) {
            OGProfile *p = [self.demoHiddenProfiles objectAtIndex:i];
            if (p.profileId == profileId) {
                [self.demoHiddenProfiles removeObjectAtIndex:i];
                if (![self.demoProfiles containsObject:p]) [self.demoProfiles addObject:p];
            }
        }
        OGMain(^{ if (completion) completion(nil); });
        return;
    }
    NSString *path = [NSString stringWithFormat:@"/v1/hides/%lld", profileId];
    [self jsonRequest:@"DELETE" path:path body:nil completion:^(id json, NSError *error) {
        if (completion) completion(error);
    }];
}

#pragma mark - Favorite Notes & Safety Reports

- (void)fetchFavoriteNoteForProfileId:(long long)profileId completion:(void (^)(NSString *notes, NSString *phoneNumber, NSError *error))completion
{
    if ([TNSettings demoMode]) {
        NSDictionary *d = [self.demoFavoriteNotes objectForKey:@(profileId)];
        OGMain(^{ if (completion) completion(OGStr([d objectForKey:@"notes"]) ?: @"", OGStr([d objectForKey:@"phoneNumber"]) ?: @"", nil); });
        return;
    }
    NSString *path = [NSString stringWithFormat:@"/v1/favorites/notes/%lld", profileId];
    [self jsonRequest:@"GET" path:path body:nil completion:^(id json, NSError *error) {
        NSDictionary *d = OGDict(json);
        if (error && !d) {
            if (completion) completion(@"", @"", error);
            return;
        }
        if (completion) completion(OGStr([d objectForKey:@"notes"]) ?: @"", OGStr([d objectForKey:@"phoneNumber"]) ?: @"", nil);
    }];
}

- (void)saveFavoriteNoteForProfileId:(long long)profileId notes:(NSString *)notes phoneNumber:(NSString *)phoneNumber completion:(void (^)(NSError *error))completion
{
    if ([TNSettings demoMode]) {
        [self.demoFavoriteNotes setObject:@{@"notes": notes ?: @"", @"phoneNumber": phoneNumber ?: @""} forKey:@(profileId)];
        OGMain(^{ if (completion) completion(nil); });
        return;
    }
    NSString *path = [NSString stringWithFormat:@"/v1/favorites/notes/%lld", profileId];
    [self jsonRequest:@"PUT" path:path body:@{@"notes": notes ?: @"", @"phoneNumber": phoneNumber ?: @""} completion:^(id json, NSError *error) {
        if (completion) completion(error);
    }];
}

- (void)deleteFavoriteNoteForProfileId:(long long)profileId completion:(void (^)(NSError *error))completion
{
    if ([TNSettings demoMode]) {
        [self.demoFavoriteNotes removeObjectForKey:@(profileId)];
        OGMain(^{ if (completion) completion(nil); });
        return;
    }
    NSString *path = [NSString stringWithFormat:@"/v1/favorites/notes/%lld", profileId];
    [self jsonRequest:@"DELETE" path:path body:nil completion:^(id json, NSError *error) {
        if (completion) completion(error);
    }];
}

- (void)reportProfileId:(long long)profileId reason:(NSString *)reason comment:(NSString *)comment location:(NSString *)location completion:(void (^)(NSError *error))completion
{
    if ([TNSettings demoMode]) {
        OGMain(^{ if (completion) completion(nil); });
        return;
    }
    NSString *path = [NSString stringWithFormat:@"/v3.1/flags/%lld", profileId];
    NSDictionary *body = @{
        @"reason": reason.length ? reason : @"SPAM",
        @"comment": comment ?: @"",
        @"locations": @[location.length ? location : @"PROFILE_INFORMATION"]
    };
    [self jsonRequest:@"POST" path:path body:body completion:^(id json, NSError *error) {
        if (completion) completion(error);
    }];
}

- (void)reportRightNowPostId:(long long)postId profileId:(long long)profileId reason:(NSString *)reason comment:(NSString *)comment completion:(void (^)(NSError *error))completion
{
    if ([TNSettings demoMode]) {
        OGMain(^{ if (completion) completion(nil); });
        return;
    }
    if (profileId > 0) {
        NSString *path = [NSString stringWithFormat:@"/v3.1/flags/%lld", profileId];
        NSDictionary *body = @{
            @"reason": reason.length ? reason : @"SPAM",
            @"comment": comment ?: @"",
            @"locations": @[@"RIGHT_NOW_TEXT"],
            @"rightNowInfo": @{@"postId": @(postId)}
        };
        [self jsonRequest:@"POST" path:path body:body completion:^(id json, NSError *error) {
            if (completion) completion(error);
        }];
        return;
    }
    NSString *path = [NSString stringWithFormat:@"/v1/flags/right-now/%lld", postId];
    NSDictionary *body = @{
        @"reason": reason.length ? reason : @"SPAM",
        @"comment": comment ?: @"",
        @"locations": @[@"RIGHT_NOW_TEXT"]
    };
    [self jsonRequest:@"POST" path:path body:body completion:^(id json, NSError *error) {
        if (completion) completion(error);
    }];
}

#pragma mark - Account Preferences

- (void)fetchAccountPreferencesWithCompletion:(void (^)(OGAccountPreferences *prefs, NSError *error))completion
{
    if ([TNSettings demoMode]) {
        OGMain(^{ if (completion) completion(self.demoPrefs, nil); });
        return;
    }
    [self jsonRequest:@"GET" path:@"/v3/me/prefs/settings" body:nil completion:^(id json, NSError *error) {
        if (error) {
            if (completion) completion(nil, error);
            return;
        }
        OGAccountPreferences *p = [OGAccountPreferences fromDict:OGDict(json)];
        if (completion) completion(p, nil);
    }];
}

- (void)updateAccountPreferences:(NSDictionary *)settingsPatch completion:(void (^)(NSError *error))completion
{
    if ([TNSettings demoMode]) {
        if ([settingsPatch objectForKey:@"approximateDistance"]) self.demoPrefs.approximateDistance = OGBool([settingsPatch objectForKey:@"approximateDistance"]);
        if ([settingsPatch objectForKey:@"hideViewedMe"]) self.demoPrefs.hideViewedMe = OGBool([settingsPatch objectForKey:@"hideViewedMe"]);
        if ([settingsPatch objectForKey:@"incognito"]) self.demoPrefs.incognito = OGBool([settingsPatch objectForKey:@"incognito"]);
        if ([settingsPatch objectForKey:@"locationSearchOptOut"]) self.demoPrefs.locationSearchOptOut = OGBool([settingsPatch objectForKey:@"locationSearchOptOut"]);
        if ([settingsPatch objectForKey:@"viewRightNowNsfw"]) self.demoPrefs.viewRightNowNsfw = OGBool([settingsPatch objectForKey:@"viewRightNowNsfw"]);
        OGMain(^{ if (completion) completion(nil); });
        return;
    }
    [self jsonRequest:@"PUT" path:@"/v3/me/prefs/settings" body:@{@"settings": settingsPatch ?: @{}} completion:^(id json, NSError *error) {
        if (completion) completion(error);
    }];
}

#pragma mark - Chat Drawer & GIPHY

- (void)fetchChatDrawerMediaWithCompletion:(void (^)(NSArray *drawerItems, NSError *error))completion
{
    if ([TNSettings demoMode]) {
        OGMain(^{ if (completion) completion([self.demoDrawerMedia copy], nil); });
        return;
    }
    [self jsonRequest:@"GET" path:@"/v4/chat/media/drawer" body:nil completion:^(id json, NSError *error) {
        if (error) {
            if (completion) completion(nil, error);
            return;
        }
        NSMutableArray *out = [NSMutableArray array];
        for (id it in OGArr(json)) {
            OGDrawerMedia *dm = [OGDrawerMedia fromDict:OGDict(it)];
            if (dm && dm.mediaId > 0) [out addObject:dm];
        }
        if (completion) completion(out, nil);
    }];
}

- (void)deleteChatDrawerMediaId:(long long)mediaId completion:(void (^)(NSError *error))completion
{
    if ([TNSettings demoMode]) {
        for (NSInteger i = self.demoDrawerMedia.count - 1; i >= 0; i--) {
            if (((OGDrawerMedia *)[self.demoDrawerMedia objectAtIndex:i]).mediaId == mediaId) {
                [self.demoDrawerMedia removeObjectAtIndex:i];
            }
        }
        OGMain(^{ if (completion) completion(nil); });
        return;
    }
    NSString *path = [NSString stringWithFormat:@"/v4/chat/media/drawer/%lld", mediaId];
    [self jsonRequest:@"DELETE" path:path body:nil completion:^(id json, NSError *error) {
        if (completion) completion(error);
    }];
}

- (void)fetchGiphyURL:(NSString *)urlString completion:(void (^)(NSArray *gifs, NSError *error))completion
{
    NSArray *headers = @[
        @[@"accept", @"application/json"],
        @[@"user-agent", [[OGAuth shared] currentUserAgent]]
    ];
    [TNHTTP request:@"GET" url:urlString orderedHeaderPairs:headers body:nil gzipOnly:YES followRedirects:YES retries:1 completion:^(NSInteger status, NSData *body, NSDictionary *respHeaders, NSError *error) {
        if (error || status < 200 || status >= 300) {
            if (completion) completion(nil, error ?: OGMakeError(status ?: -1, @"GIPHY request failed"));
            return;
        }
        id parsed = [TNUtils JSONObjectFromData:body];
        NSMutableArray *out = [NSMutableArray array];
        for (id it in OGArr([OGDict(parsed) objectForKey:@"data"])) {
            OGGiphyItem *g = [OGGiphyItem fromDict:OGDict(it)];
            if (g) [out addObject:g];
        }
        if (completion) completion(out, nil);
    }];
}

- (void)fetchTrendingGifsOffset:(NSInteger)offset completion:(void (^)(NSArray *gifs, NSError *error))completion
{
    if ([TNSettings demoMode]) {
        OGGiphyItem *g1 = [[OGGiphyItem alloc] init];
        g1.gifId = @"demo-gif-1"; g1.title = @"Wave Hello"; g1.stillUrl = @"demo://avatar/4/GIF";
        g1.animatedUrl = @"demo://avatar/4/GIF"; g1.tileUrl = @"demo://avatar/4/GIF"; g1.width = 240; g1.height = 240;
        OGGiphyItem *g2 = [[OGGiphyItem alloc] init];
        g2.gifId = @"demo-gif-2"; g2.title = @"Cheers"; g2.stillUrl = @"demo://avatar/5/GIF2";
        g2.animatedUrl = @"demo://avatar/5/GIF2"; g2.tileUrl = @"demo://avatar/5/GIF2"; g2.width = 240; g2.height = 240;
        OGMain(^{ if (completion) completion(@[g1, g2], nil); });
        return;
    }
    NSString *url = [NSString stringWithFormat:@"https://api.giphy.com/v1/gifs/trending?limit=30&rating=r&offset=%ld&api_key=zf7gBZ531pHaTJN3ne0jDdAepsNreB2X", (long)offset];
    [self fetchGiphyURL:url completion:completion];
}

- (void)searchGifsQuery:(NSString *)query offset:(NSInteger)offset completion:(void (^)(NSArray *gifs, NSError *error))completion
{
    if ([TNSettings demoMode]) {
        [self fetchTrendingGifsOffset:0 completion:completion];
        return;
    }
    NSString *url = [NSString stringWithFormat:@"https://api.giphy.com/v1/gifs/search?limit=30&rating=r&q=%@&offset=%ld&api_key=zf7gBZ531pHaTJN3ne0jDdAepsNreB2X",
                     [TNUtils urlEncode:query ?: @""], (long)offset];
    [self fetchGiphyURL:url completion:completion];
}

#pragma mark - Offline Demo Fixtures

- (void)buildDemoFixtures
{
    long long nowMs = (long long)([[NSDate date] timeIntervalSince1970] * 1000.0);

    OGProfile *me = [[OGProfile alloc] init];
    me.profileId = 9990001;
    me.displayName = @"You (Preview)";
    me.age = 27;
    me.showAge = YES;
    me.primaryImageURL = @"demo://avatar/0/YOU";
    me.aboutMe = @"Classic iOS 6 OGrind client running with TLS 1.3 + custom theme.";
    me.sexualPosition = 2;
    me.bodyType = 2;
    me.relationshipStatus = 1;
    me.lookingFor = @[@1, @2, @4];
    me.tribes = @[@3, @5];
    me.meetAt = @[@1, @2];
    me.isOnline = YES;
    self.myProfile = me;

    static const struct {
        long long pid;
        __unsafe_unretained NSString *name;
        __unsafe_unretained NSString *initials;
        NSInteger age;
        double dist;
        BOOL online;
        BOOL isNew;
        BOOL fav;
        NSInteger pos;
        NSInteger bt;
        __unsafe_unretained NSString *about;
    } demoDefs[] = {
        { 1001, @"Lucas",  @"LU", 26,  140, YES, YES, YES, 1, 2, @"Coffee, architecture, synthwave & late walks around Vinohrady." },
        { 1002, @"Tomas",  @"TO", 29,  290, YES, NO,  NO,  3, 3, @"Gym mornings, good espresso and chill chats." },
        { 1003, @"David",  @"DA", 24,  420, YES, YES, NO,  2, 1, @"Designer & retro Apple collector. Show me your iPhone 4S." },
        { 1004, @"Filip",  @"FI", 31,  680, NO,  NO,  YES, 4, 2, @"Cooking, cycling along Vltava, easygoing vibes." },
        { 1005, @"Jakub",  @"JA", 22,  950, YES, NO,  NO,  2, 1, @"Music student. Down for drinks tonight." },
        { 1006, @"Marek",  @"MA", 34, 1250, NO,  NO,  NO,  5, 4, @"Travel, hiking, photography." },
        { 1007, @"Daniel", @"DN", 28, 1600, YES, NO,  NO,  1, 3, @"Always down for late-night ramen or cinema." },
        { 1008, @"Matej",  @"MT", 25, 2100, YES, YES, NO,  3, 2, @"Just arrived in town for the weekend!" },
        { 1009, @"Jan",    @"JN", 30, 2750, NO,  NO,  NO,  2, 2, @"Sci-fi books, swimming and specialty coffee." },
        { 1010, @"Petr",   @"PE", 33, 3400, YES, NO,  NO,  4, 3, @"Quiet evenings or lively rooftop bars." },
        { 1011, @"Ondrej", @"ON", 23, 4100, NO,  NO,  NO,  1, 1, @"Film camera geek & skater." },
        { 1012, @"Martin", @"MR", 36, 4900, YES, NO,  YES, 2, 4, @"Runner, dog owner, always smiling." },
    };

    self.demoProfiles = [NSMutableArray array];
    for (int i = 0; i < (int)(sizeof(demoDefs) / sizeof(demoDefs[0])); i++) {
        OGProfile *p = [[OGProfile alloc] init];
        p.profileId = demoDefs[i].pid;
        p.displayName = demoDefs[i].name;
        p.age = demoDefs[i].age;
        p.showAge = YES;
        p.distanceMeters = demoDefs[i].dist;
        p.hasDistance = YES;
        p.showDistance = YES;
        p.isOnline = demoDefs[i].online;
        p.onlineUntilMs = demoDefs[i].online ? (nowMs + 300000) : 0;
        p.lastOnlineMs = nowMs - (i * 420000);
        p.isNew = demoDefs[i].isNew;
        p.isFavorite = demoDefs[i].fav;
        p.sexualPosition = demoDefs[i].pos;
        p.bodyType = demoDefs[i].bt;
        p.relationshipStatus = 1;
        p.lookingFor = @[@1, @2];
        p.tribes = @[@3, @7];
        p.meetAt = @[@1, @2, @4];
        p.aboutMe = demoDefs[i].about;
        p.primaryImageURL = [NSString stringWithFormat:@"demo://avatar/%d/%@", i + 1, demoDefs[i].initials];
        p.mediaHashes = @[p.primaryImageURL];
        [self.demoProfiles addObject:p];
    }

    // Conversations + Messages
    self.demoConversations = [NSMutableArray array];
    self.demoMessagesByConv = [NSMutableDictionary dictionary];

    OGConversation *c1 = [[OGConversation alloc] init];
    c1.conversationId = @"demo-1001";
    c1.participantId = 1001;
    c1.name = @"Lucas";
    c1.participantMediaHash = @"demo://avatar/1/LU";
    c1.onlineUntilMs = nowMs + 300000;
    c1.distanceMeters = 140;
    c1.hasDistance = YES;
    c1.unreadCount = 1;
    c1.pinned = YES;
    c1.favorite = YES;
    c1.lastActivityTimestampMs = nowMs - 120000;
    c1.previewText = @"Hey! That iOS 6 dark gold UI looks super crisp.";
    [self.demoConversations addObject:c1];

    OGMessage *m1a = [[OGMessage alloc] init];
    m1a.messageId = @"m1"; m1a.conversationId = c1.conversationId; m1a.senderId = 1001;
    m1a.timestampMs = nowMs - 300000; m1a.type = @"Text";
    m1a.body = @{@"text": @"Hey there! Up for espresso in Vinohrady?"};

    OGMessage *m1b = [[OGMessage alloc] init];
    m1b.messageId = @"m2"; m1b.conversationId = c1.conversationId; m1b.senderId = 9990001;
    m1b.timestampMs = nowMs - 210000; m1b.type = @"Text";
    m1b.body = @{@"text": @"Sure, testing OGrind on my iOS 6 device right now!"};

    OGMessage *m1c = [[OGMessage alloc] init];
    m1c.messageId = @"m3"; m1c.conversationId = c1.conversationId; m1c.senderId = 1001;
    m1c.timestampMs = nowMs - 120000; m1c.type = @"Text";
    m1c.body = @{@"text": @"Hey! That iOS 6 dark gold UI looks super crisp."};

    [self.demoMessagesByConv setObject:[NSMutableArray arrayWithObjects:m1a, m1b, m1c, nil] forKey:c1.conversationId];

    OGConversation *c2 = [[OGConversation alloc] init];
    c2.conversationId = @"demo-1003";
    c2.participantId = 1003;
    c2.name = @"David";
    c2.participantMediaHash = @"demo://avatar/3/DA";
    c2.onlineUntilMs = nowMs + 300000;
    c2.distanceMeters = 420;
    c2.hasDistance = YES;
    c2.unreadCount = 0;
    c2.lastActivityTimestampMs = nowMs - 2600000;
    c2.previewText = @"Location";
    [self.demoConversations addObject:c2];

    OGMessage *m2a = [[OGMessage alloc] init];
    m2a.messageId = @"m4"; m2a.conversationId = c2.conversationId; m2a.senderId = 1003;
    m2a.timestampMs = nowMs - 2600000; m2a.type = @"Location";
    m2a.body = @{@"lat": @50.0755, @"lon": @14.4378};
    [self.demoMessagesByConv setObject:[NSMutableArray arrayWithObjects:m2a, nil] forKey:c2.conversationId];

    // Taps & Viewers
    self.demoTaps = [NSMutableArray array];
    for (int i = 0; i < 4; i++) {
        OGProfile *p = [self.demoProfiles objectAtIndex:i];
        OGTapItem *t = [[OGTapItem alloc] init];
        t.profileId = p.profileId;
        t.displayName = p.displayName;
        t.mediaHash = p.primaryImageURL;
        t.distanceMeters = p.distanceMeters;
        t.hasDistance = YES;
        t.timestampMs = nowMs - (i + 1) * 540000;
        t.tapType = i % 3;
        t.isOnline = p.isOnline;
        t.isMutual = (i == 0);
        [self.demoTaps addObject:t];
    }

    self.demoViews = [NSMutableArray array];
    for (int i = 2; i < 6; i++) {
        OGProfile *p = [self.demoProfiles objectAtIndex:i];
        OGTapItem *v = [[OGTapItem alloc] init];
        v.profileId = p.profileId;
        v.displayName = p.displayName;
        v.mediaHash = p.primaryImageURL;
        v.distanceMeters = p.distanceMeters;
        v.hasDistance = YES;
        v.timestampMs = nowMs - (i + 1) * 720000;
        v.isOnline = p.isOnline;
        v.isViewedItem = YES;
        [self.demoViews addObject:v];
    }

    // Albums
    OGAlbumContent *ac1 = [[OGAlbumContent alloc] init];
    ac1.contentId = 501; ac1.contentType = @"IMAGE";
    ac1.thumbUrl = @"demo://avatar/1/PH1"; ac1.fullUrl = @"demo://avatar/1/PH1";
    OGAlbumContent *ac2 = [[OGAlbumContent alloc] init];
    ac2.contentId = 502; ac2.contentType = @"IMAGE";
    ac2.thumbUrl = @"demo://avatar/3/PH2"; ac2.fullUrl = @"demo://avatar/3/PH2";

    OGAlbum *myAlb = [[OGAlbum alloc] init];
    myAlb.albumId = 7001; myAlb.albumName = @"Prague Weekend"; myAlb.ownerProfileId = 9990001;
    myAlb.ownerName = @"You"; myAlb.coverUrl = @"demo://avatar/1/PH1";
    myAlb.imageCount = 2; myAlb.sharedCount = 1; myAlb.isMine = YES; myAlb.albumViewable = YES;
    myAlb.contents = @[ac1, ac2];
    self.demoMyAlbums = [NSMutableArray arrayWithObject:myAlb];

    OGAlbum *shAlb = [[OGAlbum alloc] init];
    shAlb.albumId = 7002; shAlb.albumName = @"Studio Shots"; shAlb.ownerProfileId = 1001;
    shAlb.ownerName = @"Lucas"; shAlb.coverUrl = @"demo://avatar/3/PH2";
    shAlb.imageCount = 2; shAlb.isMine = NO; shAlb.albumViewable = YES;
    shAlb.contents = @[ac2, ac1];
    self.demoSharedAlbums = [NSMutableArray arrayWithObject:shAlb];

    // Right Now Posts
    self.demoRightNowPosts = [NSMutableArray array];
    OGRightNowPost *rn1 = [[OGRightNowPost alloc] init];
    rn1.postId = 8001; rn1.profileId = 1001; rn1.displayName = @"Lucas";
    rn1.mediaHash = @"demo://avatar/1/LU"; rn1.text = @"Coffee or drinks around Vinohrady? Free next hour.";
    rn1.hosting = YES; rn1.distanceMeters = 140; rn1.hasDistance = YES; rn1.isOnline = YES;
    rn1.postedMs = nowMs - 600000; rn1.expirationMs = nowMs + 3000000;
    [self.demoRightNowPosts addObject:rn1];

    OGRightNowPost *rn2 = [[OGRightNowPost alloc] init];
    rn2.postId = 8002; rn2.profileId = 0; rn2.isDiscreet = YES; rn2.age = 27;
    rn2.sexualPosition = 3; rn2.heightCm = 181; rn2.weightGrams = 76000;
    rn2.text = @"Quick chill near Namesti Miru tonight.";
    rn2.hosting = NO; rn2.distanceMeters = 390; rn2.hasDistance = YES; rn2.isOnline = YES;
    rn2.postedMs = nowMs - 1400000; rn2.expirationMs = nowMs + 2200000;
    [self.demoRightNowPosts addObject:rn2];

    OGRightNowPost *rn3 = [[OGRightNowPost alloc] init];
    rn3.postId = 8003; rn3.profileId = 1003; rn3.displayName = @"David";
    rn3.mediaHash = @"demo://avatar/3/DA"; rn3.thumbnailUrl = @"demo://avatar/3/DA"; rn3.fullImageUrl = @"demo://avatar/3/DA";
    rn3.text = @"Showing off my retro Apple collection + wine.";
    rn3.hosting = YES; rn3.distanceMeters = 420; rn3.hasDistance = YES; rn3.isOnline = YES;
    rn3.postedMs = nowMs - 2000000; rn3.expirationMs = nowMs + 1800000;
    [self.demoRightNowPosts addObject:rn3];

    // Blocked, Hidden, Favorite Notes, Drawer Media, Prefs
    OGProfile *blockedDemo = [[OGProfile alloc] init];
    blockedDemo.profileId = 2001; blockedDemo.displayName = @"SpamBot 2001";
    blockedDemo.primaryImageURL = @"demo://avatar/6/SB";
    self.demoBlockedProfiles = [NSMutableArray arrayWithObject:blockedDemo];

    OGProfile *hiddenDemo = [[OGProfile alloc] init];
    hiddenDemo.profileId = 2002; hiddenDemo.displayName = @"Alex (Hidden)";
    hiddenDemo.primaryImageURL = @"demo://avatar/2/AL";
    self.demoHiddenProfiles = [NSMutableArray arrayWithObject:hiddenDemo];

    self.demoFavoriteNotes = [NSMutableDictionary dictionary];
    [self.demoFavoriteNotes setObject:@{@"notes": @"Met at cafe, great music taste", @"phoneNumber": @""} forKey:@(1001)];

    OGDrawerMedia *dm1 = [[OGDrawerMedia alloc] init];
    dm1.mediaId = 601; dm1.url = @"demo://avatar/1/D1"; dm1.contentType = @"image/jpeg"; dm1.createdTs = nowMs - 86400000; dm1.used = YES;
    OGDrawerMedia *dm2 = [[OGDrawerMedia alloc] init];
    dm2.mediaId = 602; dm2.url = @"demo://avatar/3/D2"; dm2.contentType = @"image/jpeg"; dm2.createdTs = nowMs - 43200000; dm2.used = NO;
    self.demoDrawerMedia = [NSMutableArray arrayWithObjects:dm1, dm2, nil];

    self.demoPrefs = [[OGAccountPreferences alloc] init];
    self.demoPrefs.approximateDistance = NO;
    self.demoPrefs.hideViewedMe = NO;
    self.demoPrefs.incognito = NO;
    self.demoPrefs.locationSearchOptOut = NO;
    self.demoPrefs.viewRightNowNsfw = YES;
}

@end
