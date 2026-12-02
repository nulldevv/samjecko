#import "OGModels.h"
#import "OGCommon.h"
#import "TNUtils.h"
#import "OGGeohash.h"

static NSString * const kOGSpoofedAppVersion = @"26.24.0.195444";
static NSString * const kOGSpoofedBuildNumber = @"195444";

@implementation OGDeviceIdentity

+ (instancetype)generateRandom
{
    static const struct {
        __unsafe_unretained NSString *mfg;
        __unsafe_unretained NSString *model;
        __unsafe_unretained NSString *res;
        __unsafe_unretained NSString *ram;
        __unsafe_unretained NSString *os;
        __unsafe_unretained NSString *build;
    } presets[] = {
        { @"Google",  @"Pixel 7",        @"2400x1080", @"8026152960",  @"Android 14", @"AP2A.240905.003" },
        { @"Google",  @"Pixel 8",        @"2400x1080", @"8026152960",  @"Android 14", @"AP2A.240905.003" },
        { @"Google",  @"Pixel 8 Pro",    @"2992x1344", @"12017676288", @"Android 15", @"BP1A.250505.005.B1" },
        { @"Google",  @"Pixel 9",        @"2424x1080", @"12017676288", @"Android 15", @"BP1A.250505.005" },
        { @"samsung", @"SM-S911B",       @"2340x1080", @"8026152960",  @"Android 14", @"UP1A.231005.007" },
        { @"samsung", @"SM-S921B",       @"2340x1080", @"8026152960",  @"Android 15", @"AP3A.240905.015.A2" },
        { @"samsung", @"SM-S928B",       @"3120x1440", @"12017676288", @"Android 15", @"AP3A.240905.015.A2" },
        { @"Xiaomi",  @"23127PN0CG",     @"2670x1200", @"12017676288", @"Android 14", @"UKQ1.230804.001" },
    };
    uint32_t idx = arc4random_uniform((uint32_t)(sizeof(presets) / sizeof(presets[0])));
    OGDeviceIdentity *d = [[OGDeviceIdentity alloc] init];
    NSMutableString *hex = [NSMutableString stringWithCapacity:16];
    for (int i = 0; i < 8; i++) [hex appendFormat:@"%02x", arc4random_uniform(256)];
    d.deviceId = hex;

    uint8_t u[16];
    for (int i = 0; i < 16; i++) u[i] = (uint8_t)arc4random_uniform(256);
    u[6] = (u[6] & 0x0F) | 0x40;
    u[8] = (u[8] & 0x3F) | 0x80;
    d.advertisingId = [NSString stringWithFormat:@"%02x%02x%02x%02x-%02x%02x-%02x%02x-%02x%02x-%02x%02x%02x%02x%02x%02x",
                       u[0], u[1], u[2], u[3], u[4], u[5], u[6], u[7],
                       u[8], u[9], u[10], u[11], u[12], u[13], u[14], u[15]];

    d.manufacturer = presets[idx].mfg;
    d.deviceModel = presets[idx].model;
    d.screenResolution = presets[idx].res;
    d.totalRam = presets[idx].ram;
    d.os = presets[idx].os;
    d.buildId = presets[idx].build;
    d.timezone = [[NSTimeZone localTimeZone] name] ?: @"Europe/Prague";
    return d;
}

+ (instancetype)fromDictionary:(NSDictionary *)dict
{
    if (![dict isKindOfClass:[NSDictionary class]]) return nil;
    NSString *did = OGStr([dict objectForKey:@"deviceId"]);
    if (did.length < 8) return nil;
    OGDeviceIdentity *d = [[OGDeviceIdentity alloc] init];
    d.deviceId = did;
    d.advertisingId = OGStr([dict objectForKey:@"advertisingId"]) ?: @"00000000-0000-0000-0000-000000000000";
    d.os = OGStr([dict objectForKey:@"os"]) ?: @"Android 14";
    d.deviceModel = OGStr([dict objectForKey:@"deviceModel"]) ?: @"Pixel 8";
    d.manufacturer = OGStr([dict objectForKey:@"manufacturer"]) ?: @"Google";
    d.screenResolution = OGStr([dict objectForKey:@"screenResolution"]) ?: @"2400x1080";
    d.totalRam = OGStr([dict objectForKey:@"totalRam"]) ?: @"8026152960";
    d.buildId = OGStr([dict objectForKey:@"buildId"]) ?: @"AP2A.240905.003";
    d.timezone = OGStr([dict objectForKey:@"timezone"]) ?: ([[NSTimeZone localTimeZone] name] ?: @"Europe/Prague");
    return d;
}

- (NSDictionary *)toDictionary
{
    return @{
        @"deviceId": self.deviceId ?: @"",
        @"advertisingId": self.advertisingId ?: @"",
        @"os": self.os ?: @"",
        @"deviceModel": self.deviceModel ?: @"",
        @"manufacturer": self.manufacturer ?: @"",
        @"screenResolution": self.screenResolution ?: @"",
        @"totalRam": self.totalRam ?: @"",
        @"buildId": self.buildId ?: @"",
        @"timezone": self.timezone ?: @"Europe/Prague",
    };
}

- (NSString *)lDeviceInfoHeader
{
    return [NSString stringWithFormat:@"%@;GLOBAL;2;%@;%@;%@",
            self.deviceId, self.totalRam, self.screenResolution, self.advertisingId];
}

- (NSString *)userAgentWithTier:(NSString *)tier
{
    return [NSString stringWithFormat:@"grindr3/%@;%@;%@;%@;%@;%@",
            kOGSpoofedAppVersion, kOGSpoofedBuildNumber, tier.length ? tier : @"Free",
            self.os, self.deviceModel, self.manufacturer];
}

@end

static long long OGNum64(id v)
{
    if ([v isKindOfClass:[NSNumber class]] || [v isKindOfClass:[NSString class]]) return [v longLongValue];
    return 0;
}

@implementation OGProfile

- (instancetype)init
{
    if ((self = [super init])) {
        _tapType = -1;
    }
    return self;
}

+ (instancetype)fromCascadeItem:(NSDictionary *)item
{
    NSDictionary *root = OGDict(item);
    if (!root) return nil;
    NSString *type = OGStr([root objectForKey:@"type"]);
    NSDictionary *data = OGDict([root objectForKey:@"data"]);
    if (!data) return nil;

    BOOL partial = NO;
    if ([type isEqualToString:@"full_profile_v1"] ||
        [type isEqualToString:@"hidden_profile_v1"] ||
        [type isEqualToString:@"smart_boost_profile_v1"]) {
        partial = NO;
    } else if ([type isEqualToString:@"partial_profile_v1"]) {
        partial = YES;
    } else if ([type isEqualToString:@"sponsored_profile_v1"]) {
        data = OGDict([data objectForKey:@"alternativeProfile"]);
        if (!data) return nil;
    } else {
        return nil;
    }

    long long pid = OGNum64([data objectForKey:@"profileId"]);
    if (pid <= 0) return nil;

    OGProfile *p = [[OGProfile alloc] init];
    p.profileId = pid;
    p.isPartial = partial;
    p.displayName = OGStr([data objectForKey:@"displayName"]);
    p.age = OGInt([data objectForKey:@"age"]);
    p.showAge = p.age > 0;
    if ([data objectForKey:@"distanceMeters"] && ![[data objectForKey:@"distanceMeters"] isKindOfClass:[NSNull class]]) {
        p.distanceMeters = OGDbl([data objectForKey:@"distanceMeters"]);
        p.hasDistance = YES;
        p.showDistance = YES;
    }
    p.primaryImageURL = OGStr([data objectForKey:@"primaryImageUrl"]);
    p.onlineUntilMs = OGNum64([data objectForKey:@"onlineUntil"]);
    p.lastOnlineMs = OGNum64([data objectForKey:@"lastOnline"]);
    long long nowMs = (long long)([[NSDate date] timeIntervalSince1970] * 1000.0);
    p.isOnline = p.onlineUntilMs > nowMs;
    p.isFavorite = OGBool([data objectForKey:@"favorite"]);
    p.isVisiting = OGBool([data objectForKey:@"isVisiting"]);
    p.sexualPosition = OGInt([data objectForKey:@"sexualPosition"]);
    p.bodyType = OGInt([data objectForKey:@"bodyType"]);
    p.heightCm = OGDbl([data objectForKey:@"heightCm"]);
    p.weightGrams = OGDbl([data objectForKey:@"weightGrams"]);
    p.rightNowStatus = OGStr([data objectForKey:@"rightNow"]);
    return p;
}

+ (instancetype)fromFullProfileDict:(NSDictionary *)data
{
    if (![data isKindOfClass:[NSDictionary class]]) return nil;
    long long pid = OGNum64([data objectForKey:@"profileId"]);
    if (pid <= 0) return nil;

    OGProfile *p = [[OGProfile alloc] init];
    p.profileId = pid;
    p.displayName = OGStr([data objectForKey:@"displayName"]);
    p.age = OGInt([data objectForKey:@"age"]);
    p.showAge = OGBool([data objectForKey:@"showAge"]);
    if ([data objectForKey:@"distance"] && ![[data objectForKey:@"distance"] isKindOfClass:[NSNull class]]) {
        p.distanceMeters = OGDbl([data objectForKey:@"distance"]);
        p.hasDistance = YES;
    }
    p.showDistance = OGBool([data objectForKey:@"showDistance"]);
    p.primaryMediaHash = OGStr([data objectForKey:@"profileImageMediaHash"]);
    p.aboutMe = OGStr([data objectForKey:@"aboutMe"]);
    p.onlineUntilMs = OGNum64([data objectForKey:@"onlineUntil"]);
    p.lastOnlineMs = OGNum64([data objectForKey:@"seen"]);
    long long nowMs = (long long)([[NSDate date] timeIntervalSince1970] * 1000.0);
    p.isOnline = p.onlineUntilMs > nowMs;
    p.isFavorite = OGBool([data objectForKey:@"isFavorite"]);
    p.isNew = OGBool([data objectForKey:@"isNew"]);
    p.isVisiting = OGBool([data objectForKey:@"isVisiting"]);
    p.tapped = OGBool([data objectForKey:@"tapped"]);
    p.tapType = [data objectForKey:@"tapType"] && ![[data objectForKey:@"tapType"] isKindOfClass:[NSNull class]] ? OGInt([data objectForKey:@"tapType"]) : -1;
    p.sexualPosition = OGInt([data objectForKey:@"sexualPosition"]);
    p.bodyType = OGInt([data objectForKey:@"bodyType"]);
    p.relationshipStatus = OGInt([data objectForKey:@"relationshipStatus"]);
    p.ethnicity = OGInt([data objectForKey:@"ethnicity"]);
    p.hivStatus = OGInt([data objectForKey:@"hivStatus"]);
    p.acceptNSFWPics = OGInt([data objectForKey:@"nsfw"]);
    p.heightCm = OGDbl([data objectForKey:@"height"]);
    p.weightGrams = OGDbl([data objectForKey:@"weight"]);
    p.lookingFor = OGArr([data objectForKey:@"lookingFor"]) ?: @[];
    p.tribes = OGArr([data objectForKey:@"grindrTribes"]) ?: @[];
    p.meetAt = OGArr([data objectForKey:@"meetAt"]) ?: @[];
    p.healthPractices = OGArr([data objectForKey:@"sexualHealth"]) ?: @[];
    p.profileTags = OGArr([data objectForKey:@"profileTags"]) ?: @[];
    p.rightNowStatus = OGStr([data objectForKey:@"rightNow"]);
    p.rightNowText = OGStr([data objectForKey:@"rightNowText"]);

    NSDictionary *sn = OGDict([data objectForKey:@"socialNetworks"]);
    p.instagramId = OGStr([OGDict([sn objectForKey:@"instagram"]) objectForKey:@"userId"]);
    p.twitterId = OGStr([OGDict([sn objectForKey:@"twitter"]) objectForKey:@"userId"]);

    NSMutableArray *hashes = [NSMutableArray array];
    for (NSDictionary *m in OGArr([data objectForKey:@"medias"])) {
        NSString *h = OGStr([OGDict(m) objectForKey:@"mediaHash"]);
        if (h.length) [hashes addObject:h];
    }
    if (!hashes.count && p.primaryMediaHash.length) [hashes addObject:p.primaryMediaHash];
    p.mediaHashes = hashes;
    return p;
}

- (NSString *)bestThumbURL
{
    if (self.primaryImageURL.length) return self.primaryImageURL;
    NSString *h = self.primaryMediaHash.length ? self.primaryMediaHash : [self.mediaHashes firstObject];
    if (h.length) return [NSString stringWithFormat:@"https://cdns.grindr.com/images/thumb/320x320/%@", h];
    return nil;
}

- (NSString *)bestFullImageURL
{
    if ([self.primaryImageURL hasPrefix:@"demo://"] || [self.primaryImageURL hasPrefix:@"http"]) return self.primaryImageURL;
    NSString *h = self.primaryMediaHash.length ? self.primaryMediaHash : [self.mediaHashes firstObject];
    if ([h hasPrefix:@"http://"] || [h hasPrefix:@"https://"] || [h hasPrefix:@"demo://"]) return h;
    if (h.length) return [NSString stringWithFormat:@"https://cdns.grindr.com/images/profile/1024x1024/%@", h];
    return self.primaryImageURL;
}

- (NSArray *)allFullImageURLs
{
    NSMutableArray *urls = [NSMutableArray array];
    for (NSString *h in self.mediaHashes) {
        if (!h.length) continue;
        if ([h hasPrefix:@"http://"] || [h hasPrefix:@"https://"] || [h hasPrefix:@"demo://"]) {
            [urls addObject:h];
        } else {
            [urls addObject:[NSString stringWithFormat:@"https://cdns.grindr.com/images/profile/1024x1024/%@", h]];
        }
    }
    if (!urls.count) {
        NSString *best = [self bestFullImageURL];
        if (best.length) [urls addObject:best];
    }
    return urls;
}

+ (NSString *)positionName:(NSInteger)posId
{
    switch (posId) {
        case 1: return L(@"Top");
        case 2: return L(@"Bottom");
        case 3: return L(@"Versatile");
        case 4: return L(@"Vers Bottom");
        case 5: return L(@"Vers Top");
        case 6: return L(@"Side");
        default: return nil;
    }
}

+ (NSString *)bodyTypeName:(NSInteger)btId
{
    switch (btId) {
        case 1: return L(@"Toned");
        case 2: return L(@"Average");
        case 3: return L(@"Large");
        case 4: return L(@"Muscular");
        case 5: return L(@"Slim");
        case 6: return L(@"Stocky");
        default: return nil;
    }
}

+ (NSString *)relationshipName:(NSInteger)relId
{
    switch (relId) {
        case 1: return L(@"Single");
        case 2: return L(@"Dating");
        case 3: return L(@"Exclusive");
        case 4: return L(@"Committed");
        case 5: return L(@"Partnered");
        case 6: return L(@"Engaged");
        case 7: return L(@"Married");
        case 8: return L(@"Open Relationship");
        default: return nil;
    }
}

+ (NSString *)ethnicityName:(NSInteger)ethId
{
    switch (ethId) {
        case 1: return L(@"Asian");
        case 2: return L(@"Black");
        case 3: return L(@"Latino");
        case 4: return L(@"Middle Eastern");
        case 5: return L(@"Mixed");
        case 6: return L(@"Native American");
        case 7: return L(@"White");
        case 8: return L(@"Other");
        case 9: return L(@"South Asian");
        default: return nil;
    }
}

+ (NSString *)hivStatusName:(NSInteger)hivId
{
    switch (hivId) {
        case 1: return L(@"Negative");
        case 2: return L(@"Negative, on PrEP");
        case 3: return L(@"Positive");
        case 4: return L(@"Positive, Undetectable");
        case 5: return L(@"Prefer to discuss");
        default: return nil;
    }
}

+ (NSString *)lookingForName:(NSInteger)lfId
{
    switch (lfId) {
        case 2: return L(@"Chat");
        case 3: return L(@"Dates");
        case 4: return L(@"Friends");
        case 5: return L(@"Networking");
        case 6: return L(@"Relationship");
        case 7: return L(@"Right Now / Fun");
        default: return nil;
    }
}

+ (NSString *)tribeName:(NSInteger)tribeId
{
    switch (tribeId) {
        case 1: return L(@"Bear");
        case 2: return L(@"Clean-Cut");
        case 3: return L(@"Daddy");
        case 4: return L(@"Discreet");
        case 5: return L(@"Geek");
        case 6: return L(@"Jock");
        case 7: return L(@"Leather");
        case 8: return L(@"Otter");
        case 9: return L(@"Poz");
        case 10: return L(@"Rugged");
        case 11: return L(@"Trans");
        case 12: return L(@"Twink");
        case 13: return L(@"Sober");
        default: return nil;
    }
}

+ (NSString *)meetAtName:(NSInteger)maId
{
    switch (maId) {
        case 1: return L(@"My Place");
        case 2: return L(@"Your Place");
        case 3: return L(@"Bar");
        case 4: return L(@"Coffee Shop");
        case 5: return L(@"Restaurant");
        default: return nil;
    }
}

+ (NSArray *)allPositionIDs { return @[@1, @5, @3, @4, @2, @6]; }
+ (NSArray *)allBodyTypeIDs { return @[@5, @1, @2, @4, @6, @3]; }
+ (NSArray *)allRelationshipIDs { return @[@1, @2, @3, @4, @5, @6, @7, @8]; }
+ (NSArray *)allEthnicityIDs { return @[@1, @2, @3, @4, @5, @6, @7, @9, @8]; }
+ (NSArray *)allHivStatusIDs { return @[@1, @2, @3, @4, @5]; }
+ (NSArray *)allTribeIDs { return @[@1, @2, @3, @4, @5, @6, @7, @8, @9, @10, @13, @11, @12]; }
+ (NSArray *)allLookingForIDs { return @[@2, @3, @4, @5, @6, @7]; }
+ (NSArray *)allMeetAtIDs { return @[@1, @2, @3, @4, @5]; }

@end

@implementation OGGridFilters

- (instancetype)init
{
    if ((self = [super init])) {
        _positions = [NSMutableArray array];
        _tribes = [NSMutableArray array];
        _bodyTypes = [NSMutableArray array];
        _lookingFor = [NSMutableArray array];
    }
    return self;
}

- (id)copyWithZone:(NSZone *)zone
{
    OGGridFilters *c = [[OGGridFilters alloc] init];
    c.onlineOnly = self.onlineOnly;
    c.photoOnly = self.photoOnly;
    c.faceOnly = self.faceOnly;
    c.freshOnly = self.freshOnly;
    c.favoritesOnly = self.favoritesOnly;
    c.ageMin = self.ageMin;
    c.ageMax = self.ageMax;
    c.positions = [self.positions mutableCopy];
    c.tribes = [self.tribes mutableCopy];
    c.bodyTypes = [self.bodyTypes mutableCopy];
    c.lookingFor = [self.lookingFor mutableCopy];
    return c;
}

- (BOOL)hasActiveFilters
{
    return self.onlineOnly || self.photoOnly || self.faceOnly || self.freshOnly ||
           self.favoritesOnly || self.ageMin > 0 || self.ageMax > 0 ||
           self.positions.count > 0 || self.tribes.count > 0 ||
           self.bodyTypes.count > 0 || self.lookingFor.count > 0;
}

- (void)reset
{
    self.onlineOnly = NO;
    self.photoOnly = NO;
    self.faceOnly = NO;
    self.freshOnly = NO;
    self.favoritesOnly = NO;
    self.ageMin = 0;
    self.ageMax = 0;
    [self.positions removeAllObjects];
    [self.tribes removeAllObjects];
    [self.bodyTypes removeAllObjects];
    [self.lookingFor removeAllObjects];
}

- (NSDictionary *)cascadeQueryParamsWithGeohash:(NSString *)geohash page:(NSInteger)page
{
    NSMutableDictionary *q = [NSMutableDictionary dictionary];
    [q setObject:[OGGeohash coarsenGeohash:geohash] forKey:@"nearbyGeoHash"];
    if (page > 1) [q setObject:[NSString stringWithFormat:@"%ld", (long)page] forKey:@"pageNumber"];
    if (self.onlineOnly) [q setObject:@"true" forKey:@"onlineOnly"];
    if (self.photoOnly) [q setObject:@"true" forKey:@"photoOnly"];
    if (self.faceOnly) [q setObject:@"true" forKey:@"faceOnly"];
    if (self.freshOnly) [q setObject:@"true" forKey:@"fresh"];
    if (self.favoritesOnly) [q setObject:@"true" forKey:@"favorites"];
    if (self.ageMin >= 18) [q setObject:[NSString stringWithFormat:@"%ld", (long)self.ageMin] forKey:@"ageMin"];
    if (self.ageMax >= 18) [q setObject:[NSString stringWithFormat:@"%ld", (long)self.ageMax] forKey:@"ageMax"];
    if (self.positions.count) [q setObject:[self.positions componentsJoinedByString:@","] forKey:@"sexualPositions"];
    if (self.tribes.count) [q setObject:[self.tribes componentsJoinedByString:@","] forKey:@"tribes"];
    if (self.bodyTypes.count) [q setObject:[self.bodyTypes componentsJoinedByString:@","] forKey:@"bodyTypes"];
    if (self.lookingFor.count) [q setObject:[self.lookingFor componentsJoinedByString:@","] forKey:@"lookingFor"];
    return q;
}

@end

@implementation OGConversation

+ (instancetype)fromEntryDict:(NSDictionary *)entry
{
    NSDictionary *dict = OGDict([entry objectForKey:@"data"]) ?: OGDict(entry);
    if (!dict) return nil;
    NSString *cid = OGStr([dict objectForKey:@"conversationId"]);
    if (!cid.length) return nil;

    OGConversation *c = [[OGConversation alloc] init];
    c.conversationId = cid;
    c.name = OGStr([dict objectForKey:@"name"]) ?: L(@"Member");
    c.unreadCount = OGInt([dict objectForKey:@"unreadCount"]);
    c.lastActivityTimestampMs = OGNum64([dict objectForKey:@"lastActivityTimestamp"]);
    c.pinned = OGBool([dict objectForKey:@"pinned"]);
    c.muted = OGBool([dict objectForKey:@"muted"]);
    c.favorite = OGBool([dict objectForKey:@"favorite"]);
    c.onlineUntilMs = OGNum64([dict objectForKey:@"onlineUntil"]);

    NSDictionary *part = OGDict([OGArr([dict objectForKey:@"participants"]) firstObject]);
    if (part) {
        c.participantId = OGNum64([part objectForKey:@"profileId"]);
        c.participantMediaHash = OGStr([part objectForKey:@"primaryMediaHash"]);
        if (!c.onlineUntilMs) c.onlineUntilMs = OGNum64([part objectForKey:@"onlineUntil"]);
        c.lastOnlineMs = OGNum64([part objectForKey:@"lastOnline"]);
        if ([part objectForKey:@"distanceMetres"] && ![[part objectForKey:@"distanceMetres"] isKindOfClass:[NSNull class]]) {
            c.distanceMeters = OGDbl([part objectForKey:@"distanceMetres"]);
            c.hasDistance = YES;
        }
    }

    NSDictionary *prev = OGDict([dict objectForKey:@"preview"]);
    c.previewType = OGStr([prev objectForKey:@"type"]);
    NSString *pt = OGStr([prev objectForKey:@"text"]) ?: OGStr([prev objectForKey:@"photoContentReply"]) ?: OGStr([prev objectForKey:@"albumContentReply"]);
    if (!pt.length && c.previewType.length) {
        if ([c.previewType rangeOfString:@"Image"].location != NSNotFound) pt = L(@"[Photo]");
        else if ([c.previewType rangeOfString:@"Location"].location != NSNotFound) pt = L(@"[Location]");
        else if ([c.previewType rangeOfString:@"Album"].location != NSNotFound) pt = L(@"[Album]");
        else if ([c.previewType rangeOfString:@"Video"].location != NSNotFound) pt = L(@"[Video]");
        else if ([c.previewType rangeOfString:@"Audio"].location != NSNotFound) pt = L(@"[Audio]");
        else pt = [NSString stringWithFormat:@"[%@]", c.previewType];
    }
    c.previewText = pt ?: @"";
    return c;
}

- (BOOL)isParticipantOnline
{
    long long nowMs = (long long)([[NSDate date] timeIntervalSince1970] * 1000.0);
    return self.onlineUntilMs > nowMs;
}

- (NSString *)avatarURL
{
    if (!self.participantMediaHash.length) return nil;
    return [NSString stringWithFormat:@"https://cdns.grindr.com/images/thumb/320x320/%@", self.participantMediaHash];
}

@end

@implementation OGMessage

+ (instancetype)fromDict:(NSDictionary *)dict
{
    if (![dict isKindOfClass:[NSDictionary class]]) return nil;
    NSString *mid = OGStr([dict objectForKey:@"messageId"]);
    if (!mid.length) return nil;
    OGMessage *m = [[OGMessage alloc] init];
    m.messageId = mid;
    m.conversationId = OGStr([dict objectForKey:@"conversationId"]);
    m.senderId = OGNum64([dict objectForKey:@"senderId"]);
    m.timestampMs = OGNum64([dict objectForKey:@"timestamp"]);
    m.type = OGStr([dict objectForKey:@"type"]) ?: @"Text";
    m.body = OGDict([dict objectForKey:@"body"]) ?: @{};
    m.unsent = OGBool([dict objectForKey:@"unsent"]);
    m.reactions = OGArr([dict objectForKey:@"reactions"]) ?: @[];
    m.replyPreview = OGDict([dict objectForKey:@"replyPreview"]);
    return m;
}

- (NSString *)displaySummary
{
    if (self.unsent || [self.type isEqualToString:@"Retract"]) return L(@"Message unsent");
    if ([self.type isEqualToString:@"Text"]) return OGStr([self.body objectForKey:@"text"]) ?: @"";
    if ([self.type isEqualToString:@"Image"]) return L(@"Photo");
    if ([self.type isEqualToString:@"ExpiringImage"]) {
        NSNumber *rem = [self.body objectForKey:@"viewsRemaining"];
        if (rem && [rem respondsToSelector:@selector(integerValue)] && [rem integerValue] <= 0) {
            return L(@"Expiring Photo (Viewed)");
        }
        return L(@"Expiring Photo");
    }
    if ([self.type isEqualToString:@"Location"]) return L(@"Shared Location");
    if ([self.type isEqualToString:@"Album"] || [self.type isEqualToString:@"ExpiringAlbum"] || [self.type isEqualToString:@"ExpiringAlbumV2"]) {
        return [NSString stringWithFormat:L(@"Shared Album #%@"), OGStr([self.body objectForKey:@"albumId"]) ?: @""];
    }
    if ([self.type isEqualToString:@"AlbumContentReply"]) return OGStr([self.body objectForKey:@"albumContentReply"]) ?: L(@"Album Reply");
    if ([self.type isEqualToString:@"AlbumContentReaction"]) return L(@"Liked an album item");
    if ([self.type isEqualToString:@"ProfilePhotoReply"]) return OGStr([self.body objectForKey:@"photoContentReply"]) ?: L(@"Photo Reply");
    if ([self.type isEqualToString:@"Giphy"]) return L(@"GIF");
    if ([self.type isEqualToString:@"Video"] || [self.type isEqualToString:@"PrivateVideo"] || [self.type isEqualToString:@"NonExpiringVideo"]) return L(@"Video");
    if ([self.type isEqualToString:@"Audio"]) return L(@"Voice Message");
    if ([self.type isEqualToString:@"RightNowRequest"]) return L(@"Right Now Post Shared");
    return [NSString stringWithFormat:@"[%@]", self.type];
}

- (NSString *)imageMediaURL
{
    NSString *u = OGStr([self.body objectForKey:@"url"]);
    if (u.length) return u;
    // Prefer stillUrl over animated WebP for iOS 5-10 UIImage compatibility on Giphy
    NSString *still = OGStr([self.body objectForKey:@"stillPath"]);
    if ([self.type isEqualToString:@"Giphy"] && still.length) return still;
    NSString *up = OGStr([self.body objectForKey:@"urlPath"]);
    if (up.length) return up;
    NSString *cov = OGStr([self.body objectForKey:@"coverUrl"]);
    if (cov.length) return cov;
    NSString *prev = OGStr([self.body objectForKey:@"previewUrl"]);
    if (prev.length) return prev;
    if ([self.type isEqualToString:@"ProfilePhotoReply"] || [self.type isEqualToString:@"Image"]) {
        NSString *ih = OGStr([self.body objectForKey:@"imageHash"]);
        if ([ih hasPrefix:@"http://"] || [ih hasPrefix:@"https://"] || [ih hasPrefix:@"demo://"]) return ih;
        if (ih.length) return [NSString stringWithFormat:@"https://cdns.grindr.com/images/thumb/320x320/%@", ih];
    }
    return nil;
}

+ (NSString *)displayReactionSymbol:(id)rawType
{
    if ([rawType isKindOfClass:[NSNumber class]]) {
        NSInteger code = [rawType integerValue];
        if (code == 2) return @"*";
        if (code == 3) return @":D";
        return @"♥";
    }
    NSString *s = OGStr(rawType) ?: @"♥";
    if ([s isEqualToString:@"Heart"] || [s isEqualToString:@"1"] || [s isEqualToString:@"0"]) return @"♥";
    if ([s isEqualToString:@"Fire"] || [s isEqualToString:@"2"]) return @"*";
    if ([s isEqualToString:@"Laugh"] || [s isEqualToString:@"3"]) return @":D";
    return s;
}

- (BOOL)hasCoordinatesLat:(double *)lat lon:(double *)lon
{
    if (![self.type isEqualToString:@"Location"]) return NO;
    if (![self.body objectForKey:@"lat"] || ![self.body objectForKey:@"lon"]) return NO;
    if (lat) *lat = OGDbl([self.body objectForKey:@"lat"]);
    if (lon) *lon = OGDbl([self.body objectForKey:@"lon"]);
    return YES;
}

@end

@implementation OGTapItem

+ (instancetype)fromTapDict:(NSDictionary *)dict
{
    if (![dict isKindOfClass:[NSDictionary class]]) return nil;
    long long pid = OGNum64([dict objectForKey:@"profileId"]);
    if (pid <= 0) return nil;
    OGTapItem *item = [[OGTapItem alloc] init];
    item.profileId = pid;
    item.displayName = OGStr([dict objectForKey:@"displayName"]) ?: [NSString stringWithFormat:@"#%lld", pid];
    item.mediaHash = OGStr([dict objectForKey:@"profileImageMediaHash"]);
    if ([dict objectForKey:@"distance"] && ![[dict objectForKey:@"distance"] isKindOfClass:[NSNull class]]) {
        item.distanceMeters = OGDbl([dict objectForKey:@"distance"]);
        item.hasDistance = YES;
    }
    item.timestampMs = OGNum64([dict objectForKey:@"timestamp"]);
    item.tapType = [dict objectForKey:@"tapType"] && ![[dict objectForKey:@"tapType"] isKindOfClass:[NSNull class]] ? OGInt([dict objectForKey:@"tapType"]) : 0;
    item.isMutual = OGBool([dict objectForKey:@"isMutual"]);
    long long nowMs = (long long)([[NSDate date] timeIntervalSince1970] * 1000.0);
    item.isOnline = OGNum64([dict objectForKey:@"onlineUntil"]) > nowMs;
    item.isViewedItem = NO;
    return item;
}

+ (instancetype)fromViewerDict:(NSDictionary *)dict
{
    if (![dict isKindOfClass:[NSDictionary class]]) return nil;
    long long pid = OGNum64([dict objectForKey:@"profileId"]);
    if (pid <= 0) return nil;
    OGTapItem *item = [[OGTapItem alloc] init];
    item.profileId = pid;
    item.displayName = OGStr([dict objectForKey:@"displayName"]) ?: [NSString stringWithFormat:@"#%lld", pid];
    item.mediaHash = OGStr([dict objectForKey:@"profileImageMediaHash"]);
    if ([dict objectForKey:@"distance"] && ![[dict objectForKey:@"distance"] isKindOfClass:[NSNull class]]) {
        item.distanceMeters = OGDbl([dict objectForKey:@"distance"]);
        item.hasDistance = YES;
    }
    item.timestampMs = OGNum64([dict objectForKey:@"lastViewed"]);
    long long nowMs = (long long)([[NSDate date] timeIntervalSince1970] * 1000.0);
    item.isOnline = OGNum64([dict objectForKey:@"onlineUntil"]) > nowMs;
    item.isViewedItem = YES;
    return item;
}

- (NSString *)avatarURL
{
    if (!self.mediaHash.length) return nil;
    return [NSString stringWithFormat:@"https://cdns.grindr.com/images/thumb/320x320/%@", self.mediaHash];
}

@end

@implementation OGAlbumContent
+ (instancetype)fromDict:(NSDictionary *)dict
{
    if (![dict isKindOfClass:[NSDictionary class]]) return nil;
    OGAlbumContent *c = [[OGAlbumContent alloc] init];
    c.contentId = OGNum64([dict objectForKey:@"contentId"]);
    c.contentType = OGStr([dict objectForKey:@"contentType"]) ?: @"image/jpeg";
    c.thumbUrl = OGStr([dict objectForKey:@"thumbUrl"]) ?: OGStr([dict objectForKey:@"coverUrl"]);
    c.fullUrl = OGStr([dict objectForKey:@"url"]);
    c.isVideo = [[c.contentType lowercaseString] hasPrefix:@"video"];
    return c;
}
@end

@implementation OGAlbum
+ (instancetype)fromMyAlbumDict:(NSDictionary *)dict
{
    if (![dict isKindOfClass:[NSDictionary class]]) return nil;
    OGAlbum *a = [[OGAlbum alloc] init];
    a.albumId = OGNum64([dict objectForKey:@"albumId"]);
    a.albumName = OGStr([dict objectForKey:@"albumName"]) ?: [NSString stringWithFormat:L(@"Album #%lld"), a.albumId];
    a.ownerProfileId = OGNum64([dict objectForKey:@"profileId"]);
    a.sharedCount = OGInt([dict objectForKey:@"sharedCount"]);
    a.isMine = YES;
    a.albumViewable = YES;
    NSMutableArray *arr = [NSMutableArray array];
    NSInteger imgs = 0, vids = 0;
    for (NSDictionary *cd in OGArr([dict objectForKey:@"content"])) {
        OGAlbumContent *c = [OGAlbumContent fromDict:cd];
        if (c) {
            [arr addObject:c];
            if (c.isVideo) vids++; else imgs++;
            if (!a.coverUrl.length) a.coverUrl = c.thumbUrl;
        }
    }
    a.contents = arr;
    a.imageCount = imgs;
    a.videoCount = vids;
    return a;
}

+ (instancetype)fromSharedAlbumDict:(NSDictionary *)dict
{
    if (![dict isKindOfClass:[NSDictionary class]]) return nil;
    OGAlbum *a = [[OGAlbum alloc] init];
    a.albumId = OGNum64([dict objectForKey:@"albumId"]);
    a.albumName = OGStr([dict objectForKey:@"name"]) ?: [NSString stringWithFormat:L(@"Shared Album #%lld"), a.albumId];
    a.ownerProfileId = OGNum64([dict objectForKey:@"ownerProfileId"]);
    NSDictionary *prof = OGDict([dict objectForKey:@"profile"]);
    a.ownerName = OGStr([prof objectForKey:@"displayName"]) ?: [NSString stringWithFormat:@"#%lld", a.ownerProfileId];
    NSDictionary *cov = OGDict([dict objectForKey:@"coverContent"]);
    a.coverUrl = OGStr([cov objectForKey:@"thumbUrl"]) ?: OGStr([cov objectForKey:@"coverUrl"]);
    a.imageCount = OGInt([dict objectForKey:@"imageCount"]);
    a.videoCount = OGInt([dict objectForKey:@"videoCount"]);
    a.albumViewable = OGBool([dict objectForKey:@"albumViewable"]);
    a.isMine = NO;
    return a;
}
@end

@implementation OGPlaceResult
+ (instancetype)fromDict:(NSDictionary *)dict
{
    if (![dict isKindOfClass:[NSDictionary class]]) return nil;
    OGPlaceResult *p = [[OGPlaceResult alloc] init];
    p.name = OGStr([dict objectForKey:@"name"]) ?: @"";
    p.address = OGStr([dict objectForKey:@"address"]);
    p.lat = OGDbl([dict objectForKey:@"lat"]);
    p.lon = OGDbl([dict objectForKey:@"lon"]);
    return p;
}
@end

@implementation OGRightNowPost

+ (instancetype)fromFeedItem:(NSDictionary *)item
{
    if (![item isKindOfClass:[NSDictionary class]]) return nil;
    NSString *itemType = OGStr([item objectForKey:@"type"]);
    NSDictionary *data = OGDict([item objectForKey:@"data"]) ?: item;
    if (!data) return nil;
    if ([itemType isEqualToString:@"curated_post_v1"] || [itemType isEqualToString:@"upsell_insert_v1"]) return nil;

    OGRightNowPost *p = [[OGRightNowPost alloc] init];
    p.postId = OGNum64([data objectForKey:@"id"]);
    if (p.postId <= 0) return nil;
    p.profileId = OGNum64([data objectForKey:@"profileId"]);
    p.displayName = OGStr([data objectForKey:@"displayName"]);
    p.mediaHash = OGStr([data objectForKey:@"mediaHash"]);
    p.text = OGStr([data objectForKey:@"text"]) ?: @"";
    p.hosting = OGBool([data objectForKey:@"hosting"]);
    p.postedMs = OGNum64([data objectForKey:@"posted"]);
    p.expirationMs = OGNum64([data objectForKey:@"expiration"]);
    p.isFavorite = OGBool([data objectForKey:@"favorite"]);
    p.isDiscreet = ([itemType hasPrefix:@"discreet_"] || p.profileId <= 0);
    p.isLocked = ([itemType rangeOfString:@"locked"].location != NSNotFound);

    long long nowMs = (long long)([[NSDate date] timeIntervalSince1970] * 1000.0);
    p.isOnline = OGNum64([data objectForKey:@"onlineUntil"]) > nowMs;

    if ([data objectForKey:@"distance"] && ![[data objectForKey:@"distance"] isKindOfClass:[NSNull class]]) {
        p.distanceMeters = OGDbl([data objectForKey:@"distance"]);
        p.hasDistance = YES;
    }

    NSArray *mediaArr = OGArr([data objectForKey:@"media"]);
    if (mediaArr.count > 0) {
        NSDictionary *m0 = OGDict([mediaArr objectAtIndex:0]);
        NSDictionary *mdata = OGDict([m0 objectForKey:@"data"]) ?: m0;
        p.thumbnailUrl = OGStr([mdata objectForKey:@"thumbnailUrl"]);
        p.fullImageUrl = OGStr([mdata objectForKey:@"fullImageUrl"]);
    }

    NSDictionary *pf = OGDict([data objectForKey:@"profileFields"]);
    if (pf) {
        p.age = OGInt([pf objectForKey:@"age"]);
        p.heightCm = OGDbl([pf objectForKey:@"height"]);
        p.weightGrams = OGDbl([pf objectForKey:@"weight"]);
        p.sexualPosition = OGInt([pf objectForKey:@"position"]);
    }
    return p;
}

+ (instancetype)fromPostDetailsDict:(NSDictionary *)dict
{
    if (![dict isKindOfClass:[NSDictionary class]]) return nil;
    NSDictionary *d = OGDict([dict objectForKey:@"post"]) ?: dict;
    if (!d) return nil;
    OGRightNowPost *p = [[OGRightNowPost alloc] init];
    p.postId = OGNum64([d objectForKey:@"id"]);
    if (p.postId <= 0) return nil;
    p.profileId = OGNum64([d objectForKey:@"profileId"]);
    p.postedMs = OGNum64([d objectForKey:@"posted"]);
    p.expirationMs = OGNum64([d objectForKey:@"expiration"]);
    p.hosting = OGBool([d objectForKey:@"hosting"]);
    p.postStatus = OGStr([d objectForKey:@"postStatus"]);
    p.text = OGStr([d objectForKey:@"activeText"]) ?: OGStr([OGDict([d objectForKey:@"moderatedText"]) objectForKey:@"text"]) ?: OGStr([d objectForKey:@"text"]) ?: @"";
    NSArray *mediaArr = OGArr([d objectForKey:@"media"]);
    if (mediaArr.count > 0) {
        NSDictionary *m0 = OGDict([mediaArr objectAtIndex:0]);
        p.thumbnailUrl = OGStr([m0 objectForKey:@"thumbnailUrl"]);
        p.fullImageUrl = OGStr([m0 objectForKey:@"fullImageUrl"]);
    }
    return p;
}

- (NSString *)bestImageURL
{
    if (self.fullImageUrl.length) return self.fullImageUrl;
    if (self.thumbnailUrl.length) return self.thumbnailUrl;
    return [self avatarURL];
}

- (NSString *)avatarURL
{
    if (!self.mediaHash.length) return nil;
    if ([self.mediaHash hasPrefix:@"http://"] || [self.mediaHash hasPrefix:@"https://"] || [self.mediaHash hasPrefix:@"demo://"]) {
        return self.mediaHash;
    }
    return [NSString stringWithFormat:@"https://cdns.grindr.com/images/thumb/320x320/%@", self.mediaHash];
}

@end

@implementation OGDrawerMedia

+ (instancetype)fromDict:(NSDictionary *)dict
{
    if (![dict isKindOfClass:[NSDictionary class]]) return nil;
    OGDrawerMedia *m = [[OGDrawerMedia alloc] init];
    m.mediaId = OGNum64([dict objectForKey:@"id"]);
    m.url = OGStr([dict objectForKey:@"url"]);
    m.contentType = OGStr([dict objectForKey:@"contentType"]) ?: @"image/jpeg";
    m.createdTs = OGNum64([dict objectForKey:@"createdTs"]);
    m.used = OGBool([dict objectForKey:@"used"]);
    return m;
}

@end

@implementation OGGiphyItem

+ (instancetype)fromDict:(NSDictionary *)dict
{
    if (![dict isKindOfClass:[NSDictionary class]]) return nil;
    NSString *gid = OGStr([dict objectForKey:@"id"]);
    NSDictionary *images = OGDict([dict objectForKey:@"images"]);
    NSDictionary *still = OGDict([images objectForKey:@"fixed_height_still"]);
    NSDictionary *anim = OGDict([images objectForKey:@"fixed_height"]);
    NSDictionary *down = OGDict([images objectForKey:@"fixed_width_downsampled"]);
    if (!gid.length || !anim) return nil;

    OGGiphyItem *g = [[OGGiphyItem alloc] init];
    g.gifId = gid;
    g.title = OGStr([dict objectForKey:@"title"]) ?: @"GIF";
    g.animatedUrl = OGStr([anim objectForKey:@"url"]);
    g.stillUrl = OGStr([still objectForKey:@"url"]) ?: g.animatedUrl;
    g.tileUrl = OGStr([down objectForKey:@"url"]) ?: g.stillUrl;
    g.width = OGInt([anim objectForKey:@"width"]);
    g.height = OGInt([anim objectForKey:@"height"]);
    return g;
}

- (NSDictionary *)messageBodyDict
{
    return @{
        @"id": self.gifId ?: @"",
        @"urlPath": self.animatedUrl ?: @"",
        @"previewPath": self.animatedUrl ?: @"",
        @"stillPath": self.stillUrl ?: @"",
        @"width": @(MAX(100, self.width)),
        @"height": @(MAX(100, self.height)),
        @"imageHash": [NSString stringWithFormat:@"giphy/%@", self.gifId ?: @""]
    };
}

@end

@implementation OGAccountPreferences

+ (instancetype)fromDict:(NSDictionary *)dict
{
    if (![dict isKindOfClass:[NSDictionary class]]) return nil;
    OGAccountPreferences *p = [[OGAccountPreferences alloc] init];
    p.locationSearchOptOut = OGBool([dict objectForKey:@"locationSearchOptOut"]);
    p.incognito = OGBool([dict objectForKey:@"incognito"]);
    p.hideViewedMe = OGBool([dict objectForKey:@"hideViewedMe"]);
    p.approximateDistance = OGBool([dict objectForKey:@"approximateDistance"]);
    p.viewRightNowNsfw = OGBool([dict objectForKey:@"viewRightNowNsfw"]);
    return p;
}

@end
