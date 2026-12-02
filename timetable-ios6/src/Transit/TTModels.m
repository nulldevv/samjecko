#import "TTModels.h"
#import "TNCommon.h"
#import "TNUtils.h"

#pragma mark - Formatting

static NSDateFormatter *TTFormatter(NSString *tz, NSString *key, NSString *format, NSDateFormatterStyle timeStyle)
{
    static NSMutableDictionary *cache;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ cache = [NSMutableDictionary dictionary]; });
    NSString *full = [NSString stringWithFormat:@"%@|%@", key, tz ?: @""];
    NSDateFormatter *f;
    @synchronized (cache) {
        f = cache[full];
        if (!f) {
            f = [[NSDateFormatter alloc] init];
            if (format) {
                [f setDateFormat:[NSDateFormatter dateFormatFromTemplate:format options:0 locale:[NSLocale currentLocale]] ?: format];
            } else {
                [f setDateStyle:NSDateFormatterNoStyle];
                [f setTimeStyle:timeStyle];
            }
            NSTimeZone *zone = tz.length ? [NSTimeZone timeZoneWithName:tz] : nil;
            if (zone) [f setTimeZone:zone];
            cache[full] = f;
        }
    }
    return f;
}

NSString *TTTimeString(NSDate *date, NSString *tz)
{
    if (!date) return @"--:--";
    NSDateFormatter *f = TTFormatter(tz, @"time", nil, NSDateFormatterShortStyle);
    @synchronized (f) { return [f stringFromDate:date]; }
}

NSString *TTDayString(NSDate *date, NSString *tz)
{
    if (!date) return @"";
    NSDateFormatter *f = TTFormatter(tz, @"day", @"EEEdMMM", 0);
    @synchronized (f) { return [f stringFromDate:date]; }
}

NSString *TTDurationString(NSTimeInterval seconds)
{
    NSInteger minutes = (NSInteger)(seconds / 60.0 + 0.5);
    if (minutes < 1) return L(@"< 1 min");
    if (minutes < 60) return [NSString stringWithFormat:L(@"%ld min"), (long)minutes];
    return [NSString stringWithFormat:L(@"%ld h %02ld min"), (long)(minutes / 60), (long)(minutes % 60)];
}

NSString *TTDistanceString(double metres)
{
    if (metres < 1000) return [NSString stringWithFormat:@"%d m", (int)(metres + 0.5)];
    return [NSString stringWithFormat:@"%.1f km", metres / 1000.0];
}

NSString *TTModeName(NSString *mode)
{
    NSString *m = [mode uppercaseString];
    if (!m.length) return L(@"Transit");
    if ([m isEqualToString:@"WALK"]) return L(@"Walk");
    if ([m isEqualToString:@"BIKE"]) return L(@"Bike");
    if ([m isEqualToString:@"CAR"]) return L(@"Car");
    if ([m isEqualToString:@"TRAM"]) return L(@"Tram");
    if ([m isEqualToString:@"SUBWAY"]) return L(@"Metro");
    if ([m isEqualToString:@"FERRY"]) return L(@"Ferry");
    if ([m isEqualToString:@"AIRPLANE"]) return L(@"Flight");
    if ([m isEqualToString:@"BUS"]) return L(@"Bus");
    if ([m isEqualToString:@"COACH"]) return L(@"Coach");
    if ([m rangeOfString:@"RAIL"].location != NSNotFound) return L(@"Train");
    if ([m isEqualToString:@"CABLE_CAR"] || [m isEqualToString:@"FUNICULAR"] || [m isEqualToString:@"AERIAL_LIFT"]) return L(@"Cable car");
    return L(@"Transit");
}

UIColor *TTModeColor(NSString *mode)
{
    NSString *m = [mode uppercaseString];
    if ([m isEqualToString:@"WALK"] || [m isEqualToString:@"BIKE"] || [m isEqualToString:@"CAR"]) return [UIColor grayColor];
    if ([m isEqualToString:@"TRAM"]) return [UIColor colorWithRed:0.80 green:0.22 blue:0.18 alpha:1];
    if ([m isEqualToString:@"SUBWAY"]) return [UIColor colorWithRed:0.10 green:0.55 blue:0.30 alpha:1];
    if ([m isEqualToString:@"BUS"] || [m isEqualToString:@"COACH"]) return [UIColor colorWithRed:0.12 green:0.38 blue:0.72 alpha:1];
    if ([m isEqualToString:@"FERRY"]) return [UIColor colorWithRed:0.05 green:0.55 blue:0.70 alpha:1];
    if ([m rangeOfString:@"RAIL"].location != NSNotFound) return [UIColor colorWithRed:0.35 green:0.20 blue:0.60 alpha:1];
    return [UIColor colorWithRed:0.30 green:0.33 blue:0.38 alpha:1];
}

NSString *TTDelayText(NSInteger minutes, BOOL cancelled, BOOL realTime, UIColor **color)
{
    if (cancelled) {
        if (color) *color = [UIColor colorWithRed:0.80 green:0.10 blue:0.10 alpha:1];
        return L(@"Cancelled");
    }
    if (!realTime) {
        if (color) *color = [UIColor grayColor];
        return L(@"Scheduled");
    }
    if (minutes >= 1) {
        if (color) *color = [UIColor colorWithRed:0.80 green:0.10 blue:0.10 alpha:1];
        return [NSString stringWithFormat:L(@"+%ld min"), (long)minutes];
    }
    if (minutes <= -1) {
        if (color) *color = [UIColor colorWithRed:0.10 green:0.50 blue:0.20 alpha:1];
        return [NSString stringWithFormat:L(@"%ld min"), (long)minutes];
    }
    if (color) *color = [UIColor colorWithRed:0.10 green:0.50 blue:0.20 alpha:1];
    return L(@"On time");
}

static UIColor *TTColorFromHex(id hex, UIColor *fallback)
{
    NSString *s = TNStr(hex);
    if (s.length == 6) {
        UIColor *c = [TNUtils colorFromHex:s];
        if (c) return c;
    }
    return fallback;
}

static NSString *TTNonEmpty(id value)
{
    NSString *s = TNStr(value);
    return s.length ? s : nil;
}

#pragma mark - Place

@implementation TTPlace

+ (TTPlace *)placeWithName:(NSString *)name lat:(double)lat lon:(double)lon
{
    TTPlace *p = [[TTPlace alloc] init];
    p.name = name;
    p.lat = lat;
    p.lon = lon;
    return p;
}

+ (TTPlace *)placeFromGeocode:(NSDictionary *)d
{
    d = TNDict(d);
    NSString *name = TNStr(d[@"name"]);
    if (!name.length) return nil;
    TTPlace *p = [[TTPlace alloc] init];
    p.name = name;
    NSString *type = TNStr(d[@"type"]);
    if ([type isEqualToString:@"STOP"]) p.stopId = TNStr(d[@"id"]);
    p.lat = TNDbl(d[@"lat"]);
    p.lon = TNDbl(d[@"lon"]);
    p.tz = TNStr(d[@"tz"]);
    p.modes = TNArr(d[@"modes"]);
    // the area: the default (most local unique) one and the country
    NSString *local = nil;
    for (NSDictionary *a in TNArr(d[@"areas"])) {
        NSDictionary *area = TNDict(a);
        if (TNBool(area[@"default"])) local = TNStr(area[@"name"]);
    }
    if (!local) local = TNStr([TNDict([TNArr(d[@"areas"]) lastObject]) objectForKey:@"name"]);
    NSString *country = TNStr(d[@"country"]);
    NSMutableArray *parts = [NSMutableArray array];
    if (local.length) [parts addObject:local];
    if (country.length) [parts addObject:country];
    p.area = [parts componentsJoinedByString:@", "];
    return p;
}

+ (TTPlace *)placeFromStop:(NSDictionary *)d
{
    d = TNDict(d);
    NSString *name = TNStr(d[@"name"]);
    if (!name.length) return nil;
    TTPlace *p = [[TTPlace alloc] init];
    p.name = name;
    p.stopId = TTNonEmpty(d[@"parentId"]) ?: TTNonEmpty(d[@"stopId"]);
    p.lat = TNDbl(d[@"lat"]);
    p.lon = TNDbl(d[@"lon"]);
    p.tz = TNStr(d[@"tz"]);
    p.modes = TNArr(d[@"modes"]);
    return p;
}

+ (TTPlace *)placeFromStored:(NSDictionary *)d
{
    d = TNDict(d);
    if (!TNStr(d[@"name"]).length) return nil;
    TTPlace *p = [[TTPlace alloc] init];
    p.name = TNStr(d[@"name"]);
    p.stopId = TTNonEmpty(d[@"stopId"]);
    p.area = TNStr(d[@"area"]);
    p.tz = TNStr(d[@"tz"]);
    p.lat = TNDbl(d[@"lat"]);
    p.lon = TNDbl(d[@"lon"]);
    p.modes = TNArr(d[@"modes"]);
    return p;
}

- (NSDictionary *)storedDictionary
{
    NSMutableDictionary *d = [NSMutableDictionary dictionary];
    d[@"name"] = self.name ?: @"";
    if (self.stopId) d[@"stopId"] = self.stopId;
    if (self.area) d[@"area"] = self.area;
    if (self.tz) d[@"tz"] = self.tz;
    if (self.modes) d[@"modes"] = self.modes;
    d[@"lat"] = @(self.lat);
    d[@"lon"] = @(self.lon);
    return d;
}

- (BOOL)isStop { return self.stopId.length > 0; }

- (NSString *)planParameter
{
    if (self.stopId.length) return self.stopId;
    return [NSString stringWithFormat:@"%.6f,%.6f", self.lat, self.lon];
}

- (NSString *)modesText
{
    NSMutableArray *names = [NSMutableArray array];
    for (id m in self.modes) {
        NSString *n = TTModeName(TNStr(m));
        if (![names containsObject:n]) [names addObject:n];
        if (names.count >= 3) break;
    }
    return [names componentsJoinedByString:@", "];
}

@end

#pragma mark - Departure

@implementation TTDeparture

+ (TTDeparture *)departureFromDictionary:(NSDictionary *)e
{
    e = TNDict(e);
    NSDictionary *place = TNDict(e[@"place"]);
    if (!e || !place) return nil;
    TTDeparture *d = [[TTDeparture alloc] init];
    d.route = TTNonEmpty(e[@"displayName"]) ?: TTNonEmpty(e[@"routeShortName"]) ?: TTNonEmpty(e[@"tripShortName"]) ?: TTNonEmpty(e[@"routeLongName"]) ?: @"";
    d.headsign = TTNonEmpty(e[@"headsign"]) ?: TTNonEmpty(TNDict(e[@"tripTo"])[@"name"]) ?: @"";
    d.mode = TNStr(e[@"mode"]);
    d.agency = TTNonEmpty(e[@"agencyName"]);
    d.tripId = TNStr(e[@"tripId"]);
    d.track = TTNonEmpty(place[@"track"]) ?: TTNonEmpty(place[@"scheduledTrack"]);
    UIColor *fallback = TTModeColor(d.mode);
    d.color = TTColorFromHex(e[@"routeColor"], fallback);
    d.textColor = TTColorFromHex(e[@"routeTextColor"], [UIColor whiteColor]);
    d.scheduled = TNDateFromISO(place[@"scheduledDeparture"]) ?: TNDateFromISO(place[@"scheduledArrival"]);
    d.actual = TNDateFromISO(place[@"departure"]) ?: TNDateFromISO(place[@"arrival"]) ?: d.scheduled;
    if (!d.scheduled) d.scheduled = d.actual;
    d.realTime = TNBool(e[@"realTime"]);
    d.cancelled = TNBool(e[@"cancelled"]) || TNBool(e[@"tripCancelled"]) || TNBool(place[@"cancelled"]);
    if (!d.actual) return nil;
    return d;
}

- (NSInteger)delayMinutes
{
    if (!self.actual || !self.scheduled) return 0;
    double diff = [self.actual timeIntervalSinceDate:self.scheduled] / 60.0;
    return (NSInteger)(diff >= 0 ? diff + 0.5 : diff - 0.5);
}

@end

#pragma mark - Stop Call

@implementation TTStopCall

+ (TTStopCall *)callFromDictionary:(NSDictionary *)dict
{
    dict = TNDict(dict);
    if (!dict) return nil;
    TTStopCall *c = [[TTStopCall alloc] init];
    c.name = TNStr(dict[@"name"]);
    c.stopId = TTNonEmpty(dict[@"stopId"]);
    c.track = TTNonEmpty(dict[@"track"]) ?: TTNonEmpty(dict[@"scheduledTrack"]);
    c.arrival = TNDateFromISO(dict[@"arrival"]);
    c.departure = TNDateFromISO(dict[@"departure"]);
    c.scheduledArrival = TNDateFromISO(dict[@"scheduledArrival"]) ?: c.arrival;
    c.scheduledDeparture = TNDateFromISO(dict[@"scheduledDeparture"]) ?: c.departure;
    c.cancelled = TNBool(dict[@"cancelled"]);
    c.realTime = TNBool(dict[@"realTime"]);
    return c;
}

@end

#pragma mark - Leg

@implementation TTLeg

+ (TTLeg *)legFromDictionary:(NSDictionary *)d
{
    d = TNDict(d);
    if (!d) return nil;
    NSDictionary *from = TNDict(d[@"from"]);
    NSDictionary *to = TNDict(d[@"to"]);
    TTLeg *l = [[TTLeg alloc] init];
    l.mode = TNStr(d[@"mode"]);
    l.route = TTNonEmpty(d[@"displayName"]) ?: TTNonEmpty(d[@"routeShortName"]) ?: TTNonEmpty(d[@"tripShortName"]) ?: TTNonEmpty(d[@"routeLongName"]);
    l.headsign = TTNonEmpty(d[@"headsign"]);
    l.agency = TTNonEmpty(d[@"agencyName"]);
    l.tripId = TTNonEmpty(d[@"tripId"]);
    l.fromName = TNStr(from[@"name"]);
    l.toName = TNStr(to[@"name"]);
    // the journey's own ends are called "START" and "END" by the server
    if ([l.fromName isEqualToString:@"START"]) l.fromName = L(@"Start");
    if ([l.toName isEqualToString:@"END"]) l.toName = L(@"Destination");
    l.fromTrack = TTNonEmpty(from[@"track"]);
    l.toTrack = TTNonEmpty(to[@"track"]);
    l.tz = TNStr(from[@"tz"]);
    l.color = TTColorFromHex(d[@"routeColor"], TTModeColor(l.mode));
    l.textColor = TTColorFromHex(d[@"routeTextColor"], [UIColor whiteColor]);
    l.start = TNDateFromISO(d[@"startTime"]);
    l.end = TNDateFromISO(d[@"endTime"]);
    l.scheduledStart = TNDateFromISO(d[@"scheduledStartTime"]) ?: l.start;
    l.scheduledEnd = TNDateFromISO(d[@"scheduledEndTime"]) ?: l.end;
    l.realTime = TNBool(d[@"realTime"]);
    l.cancelled = TNBool(d[@"cancelled"]) || TNBool(from[@"cancelled"]) || TNBool(to[@"cancelled"]);
    NSArray *intermediates = TNArr(d[@"intermediateStops"]);
    l.stops = intermediates.count;
    if (intermediates.count) {
        NSMutableArray *calls = [NSMutableArray array];
        for (id raw in intermediates) {
            TTStopCall *sc = [TTStopCall callFromDictionary:raw];
            if (sc) [calls addObject:sc];
        }
        l.intermediateStopCalls = calls;
    }
    l.distance = TNDbl(d[@"distance"]);
    l.duration = TNDbl(d[@"duration"]);
    if (!l.start || !l.end) return nil;
    return l;
}

- (BOOL)isWalk
{
    NSString *m = [self.mode uppercaseString];
    return [m isEqualToString:@"WALK"] || [m isEqualToString:@"BIKE"] || [m isEqualToString:@"CAR"];
}

- (NSInteger)delayMinutes
{
    if (!self.start || !self.scheduledStart) return 0;
    double diff = [self.start timeIntervalSinceDate:self.scheduledStart] / 60.0;
    return (NSInteger)(diff >= 0 ? diff + 0.5 : diff - 0.5);
}

@end

#pragma mark - Itinerary

@implementation TTItinerary

+ (TTItinerary *)itineraryFromDictionary:(NSDictionary *)d
{
    d = TNDict(d);
    if (!d) return nil;
    TTItinerary *it = [[TTItinerary alloc] init];
    it.start = TNDateFromISO(d[@"startTime"]);
    it.end = TNDateFromISO(d[@"endTime"]);
    it.duration = TNDbl(d[@"duration"]);
    it.transfers = TNInt(d[@"transfers"]);
    NSMutableArray *legs = [NSMutableArray array];
    for (id raw in TNArr(d[@"legs"])) {
        TTLeg *leg = [TTLeg legFromDictionary:raw];
        if (leg) [legs addObject:leg];
    }
    it.legs = legs;
    it.tz = [(TTLeg *)legs.firstObject tz];
    if (!it.start) it.start = [(TTLeg *)legs.firstObject start];
    if (!it.end) it.end = [(TTLeg *)legs.lastObject end];
    if (it.duration <= 0 && it.start && it.end) it.duration = [it.end timeIntervalSinceDate:it.start];
    if (!legs.count || !it.start || !it.end) return nil;
    return it;
}

@end
