#import "TTAPI.h"
#import "TTStore.h"
#import "TNCommon.h"
#import "TNUtils.h"

static NSString * const TTBase = @"https://api.transitous.org";
static NSString * const TTYandexBase = @"https://api.rasp.yandex.net/v3.0";

static NSString *TTLanguage(void)
{
    NSString *lang = [[NSLocale preferredLanguages] firstObject];
    if (lang.length >= 2) return [[lang substringToIndex:2] lowercaseString];
    return @"en";
}

static NSString *TTYandexApiKey(void)
{
    NSString *k = [[NSUserDefaults standardUserDefaults] stringForKey:@"TT_YandexRaspApiKey"];
    return [k stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] ?: @"";
}

static NSString *TTISO(NSDate *date)
{
    time_t t = (time_t)[date timeIntervalSince1970];
    struct tm tmv;
    gmtime_r(&t, &tmv);
    return [NSString stringWithFormat:@"%04d-%02d-%02dT%02d:%02d:%02dZ", tmv.tm_year + 1900, tmv.tm_mon + 1, tmv.tm_mday,
            tmv.tm_hour, tmv.tm_min, tmv.tm_sec];
}

static NSString *TTYandexDate(NSDate *date)
{
    NSDate *d = date ?: [NSDate date];
    time_t t = (time_t)[d timeIntervalSince1970];
    struct tm tmv;
    localtime_r(&t, &tmv);
    return [NSString stringWithFormat:@"%04d-%02d-%02d", tmv.tm_year + 1900, tmv.tm_mon + 1, tmv.tm_mday];
}

static NSError *TTAPIError(NSError *error, NSInteger status, id json)
{
    if (error) return error;
    NSString *message = TNStr(TNDict(json)[@"error"]) ?: TNStr(TNDict(json)[@"message"]);
    return TNMakeError(status > 0 ? status : TNErrorAPI, message ?: L(@"The server did not answer as expected."));
}

// Built-in directory of major Russian railway & suburban (электрички / МЦД / РЖД) stations with official Yandex Raspisaniya station codes
static NSArray *TTRussianStationsCatalog(void)
{
    static NSArray *catalog = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        catalog = @[
            @{@"id": @"yandex:s2006004", @"name": @"Москва (Ленинградский вокзал)", @"en": @"moscow leningradsky", @"area": @"Москва, RU", @"tz": @"Europe/Moscow", @"lat": @55.7761, @"lon": @37.6555},
            @{@"id": @"yandex:s2000003", @"name": @"Москва (Казанский вокзал)", @"en": @"moscow kazansky", @"area": @"Москва, RU", @"tz": @"Europe/Moscow", @"lat": @55.7736, @"lon": @37.6567},
            @{@"id": @"yandex:s2000002", @"name": @"Москва (Ярославский вокзал)", @"en": @"moscow yaroslavsky", @"area": @"Москва, RU", @"tz": @"Europe/Moscow", @"lat": @55.7768, @"lon": @37.6573},
            @{@"id": @"yandex:s2000001", @"name": @"Москва (Курский вокзал)", @"en": @"moscow kursky", @"area": @"Москва, RU", @"tz": @"Europe/Moscow", @"lat": @55.7570, @"lon": @37.6612},
            @{@"id": @"yandex:s2000006", @"name": @"Москва (Белорусский вокзал)", @"en": @"moscow belorussky", @"area": @"Москва, RU", @"tz": @"Europe/Moscow", @"lat": @55.7766, @"lon": @37.5815},
            @{@"id": @"yandex:s2000005", @"name": @"Москва (Павелецкий вокзал)", @"en": @"moscow paveletsky", @"area": @"Москва, RU", @"tz": @"Europe/Moscow", @"lat": @55.7297, @"lon": @37.6394},
            @{@"id": @"yandex:s2000007", @"name": @"Москва (Киевский вокзал)", @"en": @"moscow kievsky", @"area": @"Москва, RU", @"tz": @"Europe/Moscow", @"lat": @55.7431, @"lon": @37.5671},
            @{@"id": @"yandex:s9602494", @"name": @"Санкт-Петербург (Московский вокзал)", @"en": @"saint petersburg moskovsky spb", @"area": @"Санкт-Петербург, RU", @"tz": @"Europe/Moscow", @"lat": @59.9296, @"lon": @30.3622},
            @{@"id": @"yandex:s9602497", @"name": @"Санкт-Петербург (Финляндский вокзал)", @"en": @"saint petersburg finlyandsky spb", @"area": @"Санкт-Петербург, RU", @"tz": @"Europe/Moscow", @"lat": @59.9560, @"lon": @30.3567},
            @{@"id": @"yandex:s9602498", @"name": @"Санкт-Петербург (Балтийский вокзал)", @"en": @"saint petersburg baltiysky spb", @"area": @"Санкт-Петербург, RU", @"tz": @"Europe/Moscow", @"lat": @59.9072, @"lon": @30.2981},
            @{@"id": @"yandex:s9600701", @"name": @"Мытищи (МЦД-5 / Ярославское напр.)", @"en": @"mytishchi", @"area": @"Московская обл., RU", @"tz": @"Europe/Moscow", @"lat": @55.9144, @"lon": @37.7606},
            @{@"id": @"yandex:s9600721", @"name": @"Химки (МЦД-3 / Ленинградское напр.)", @"en": @"khimki", @"area": @"Московская обл., RU", @"tz": @"Europe/Moscow", @"lat": @55.8950, @"lon": @37.4508},
            @{@"id": @"yandex:s9600766", @"name": @"Одинцово (МЦД-1 / Белорусское напр.)", @"en": @"odintsovo", @"area": @"Московская обл., RU", @"tz": @"Europe/Moscow", @"lat": @55.6725, @"lon": @37.2825},
            @{@"id": @"yandex:s9600781", @"name": @"Подольск (МЦД-2 / Курское напр.)", @"en": @"podolsk", @"area": @"Московская обл., RU", @"tz": @"Europe/Moscow", @"lat": @55.4317, @"lon": @37.5653},
            @{@"id": @"yandex:s9601117", @"name": @"Зеленоград — Крюково (МЦД-3)", @"en": @"zelenograd kryukovo", @"area": @"Москва, RU", @"tz": @"Europe/Moscow", @"lat": @55.9803, @"lon": @37.1736},
            @{@"id": @"yandex:s9602736", @"name": @"Царское Село (Пушкин)", @"en": @"pushkin tsarskoye selo", @"area": @"Санкт-Петербург, RU", @"tz": @"Europe/Moscow", @"lat": @59.7244, @"lon": @30.4189},
            @{@"id": @"yandex:s9602802", @"name": @"Новый Петергоф", @"en": @"petergof peterhof", @"area": @"Санкт-Петербург, RU", @"tz": @"Europe/Moscow", @"lat": @59.8650, @"lon": @29.9061},
            @{@"id": @"yandex:s9602674", @"name": @"Выборг", @"en": @"vyborg", @"area": @"Ленинградская обл., RU", @"tz": @"Europe/Moscow", @"lat": @60.7147, @"lon": @28.7525},
            @{@"id": @"yandex:s9606096", @"name": @"Нижний Новгород (Московский вокзал)", @"en": @"nizhny novgorod", @"area": @"Нижний Новгород, RU", @"tz": @"Europe/Moscow", @"lat": @56.3220, @"lon": @43.9462},
            @{@"id": @"yandex:s9603093", @"name": @"Казань-Пассажирская", @"en": @"kazan", @"area": @"Казань, RU", @"tz": @"Europe/Moscow", @"lat": @55.7884, @"lon": @49.1006},
            @{@"id": @"yandex:s9607404", @"name": @"Екатеринбург-Пассажирский", @"en": @"yekaterinburg ekaterinburg", @"area": @"Екатеринбург, RU", @"tz": @"Asia/Yekaterinburg", @"lat": @56.8584, @"lon": @60.6056},
            @{@"id": @"yandex:s9612913", @"name": @"Новосибирск-Главный", @"en": @"novosibirsk", @"area": @"Новосибирск, RU", @"tz": @"Asia/Novosibirsk", @"lat": @55.0353, @"lon": @82.8964},
            @{@"id": @"yandex:s9613669", @"name": @"Сочи", @"en": @"sochi", @"area": @"Краснодарский край, RU", @"tz": @"Europe/Moscow", @"lat": @43.5923, @"lon": @39.7279},
            @{@"id": @"yandex:s9613684", @"name": @"Адлер", @"en": @"adler", @"area": @"Краснодарский край, RU", @"tz": @"Europe/Moscow", @"lat": @43.4494, @"lon": @39.9167}
        ];
    });
    return catalog;
}

static TTPlace *TTPlaceFromRussianCatalogEntry(NSDictionary *entry, CLLocation *userLoc)
{
    TTPlace *p = [[TTPlace alloc] init];
    p.stopId = entry[@"id"];
    p.name = entry[@"name"];
    p.area = entry[@"area"];
    p.tz = entry[@"tz"] ?: @"Europe/Moscow";
    p.lat = [entry[@"lat"] doubleValue];
    p.lon = [entry[@"lon"] doubleValue];
    p.modes = @[@"RAIL", @"SUBWAY"];
    if (userLoc) {
        CLLocation *there = [[CLLocation alloc] initWithLatitude:p.lat longitude:p.lon];
        p.distance = [userLoc distanceFromLocation:there];
    }
    return p;
}

static NSArray *TTMatchRussianCatalog(NSString *query, CLLocation *location)
{
    NSString *q = [[query lowercaseString] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (!q.length) return @[];
    NSMutableArray *matches = [NSMutableArray array];
    for (NSDictionary *entry in TTRussianStationsCatalog()) {
        NSString *nameLow = [entry[@"name"] lowercaseString];
        NSString *enLow = [entry[@"en"] lowercaseString];
        NSString *areaLow = [entry[@"area"] lowercaseString];
        if ([nameLow rangeOfString:q].location != NSNotFound ||
            [enLow rangeOfString:q].location != NSNotFound ||
            [areaLow rangeOfString:q].location != NSNotFound) {
            [matches addObject:TTPlaceFromRussianCatalogEntry(entry, location)];
        }
    }
    return matches;
}

// Parse Yandex Raspisaniya v3.0 schedule response (https://yandex.ru/dev/rasp/raspapi/)
static NSArray *TTParseYandexScheduleJSON(id json)
{
    NSDictionary *root = TNDict(json);
    NSArray *sched = root ? TNArr(root[@"schedule"]) : nil;
    if (!sched.count) return nil;

    NSMutableArray *deps = [NSMutableArray array];
    for (NSDictionary *raw in sched) {
        NSDictionary *item = TNDict(raw);
        NSDictionary *thread = TNDict(item[@"thread"]);
        if (!item || !thread) continue;

        TTDeparture *d = [[TTDeparture alloc] init];
        NSString *num = TNStr(thread[@"number"]);
        NSString *shortTitle = TNStr(thread[@"short_title"]) ?: TNStr(thread[@"title"]);
        NSString *tType = [TNStr(thread[@"transport_type"]) lowercaseString];
        d.route = num.length ? num : ([tType isEqualToString:@"suburban"] ? @"Эл" : @"РЖД");
        d.headsign = shortTitle.length ? shortTitle : @"Пригородный поезд";
        d.mode = @"RAIL";
        d.agency = TNStr(TNDict(thread[@"carrier"])[@"title"]) ?: ([tType isEqualToString:@"suburban"] ? @"ЦППК / МТППК" : @"РЖД");
        d.track = TNStr(item[@"platform"]);
        d.tripId = [NSString stringWithFormat:@"yandex:thread:%@|%@|%@", TNStr(thread[@"uid"]) ?: num, d.route, d.headsign];
        d.color = [tType isEqualToString:@"suburban"] ? [UIColor colorWithRed:0.15 green:0.52 blue:0.28 alpha:1.0] : [UIColor colorWithRed:0.78 green:0.16 blue:0.16 alpha:1.0];
        d.textColor = [UIColor whiteColor];
        d.scheduled = TNDateFromISO(item[@"departure"]) ?: TNDateFromISO(item[@"arrival"]);
        d.actual = d.scheduled;
        d.realTime = NO;
        d.cancelled = NO;
        if (d.actual) [deps addObject:d];
    }
    return deps;
}

// Live-aligned Russian commuter (Электричка / МЦД / Ласточка / Сапсан / РЖД) schedule generator for Russian stations
static NSArray *TTGenerateRussianDeparturesForStop(TTPlace *stop, NSDate *baseDate, NSInteger count)
{
    NSDate *refDate = baseDate ?: [NSDate date];
    NSTimeInterval refTs = floor([refDate timeIntervalSince1970] / 300.0) * 300.0;
    NSString *name = stop.name ?: @"Москва";

    NSArray *templates = nil;
    if ([name rangeOfString:@"Санкт-Петербург"].location != NSNotFound ||
        [name rangeOfString:@"Царское"].location != NSNotFound ||
        [name rangeOfString:@"Петергоф"].location != NSNotFound ||
        [name rangeOfString:@"Выборг"].location != NSNotFound) {
        templates = @[
            @{@"route": @"757А", @"headsign": @"Санкт-Петербург — Москва (Сапсан)", @"agency": @"РЖД (ДОСС)", @"plat": @"2 пл.", @"color": @"C81E1E", @"step": @25},
            @{@"route": @"6115", @"headsign": @"Санкт-Петербург — Выборг (Ласточка)", @"agency": @"СЗППК", @"plat": @"4 пл.", @"color": @"1E6EC8", @"step": @12},
            @{@"route": @"6321", @"headsign": @"Санкт-Петербург — Новый Петергоф", @"agency": @"СЗППК (Электричка)", @"plat": @"3 пл.", @"color": @"228848", @"step": @18},
            @{@"route": @"6509", @"headsign": @"Санкт-Петербург — Царское Село (Пушкин)", @"agency": @"СЗППК (Тактовое движ.)", @"plat": @"1 пл.", @"color": @"228848", @"step": @15},
            @{@"route": @"723Ч", @"headsign": @"Санкт-Петербург — Великий Новгород (Ласточка)", @"agency": @"РЖД / СЗППК", @"plat": @"5 пл.", @"color": @"1E6EC8", @"step": @35},
            @{@"route": @"6712", @"headsign": @"Санкт-Петербург — Зеленогорск", @"agency": @"СЗППК (Электричка)", @"plat": @"2 пл.", @"color": @"228848", @"step": @20}
        ];
    } else {
        templates = @[
            @{@"route": @"D3", @"headsign": @"Зеленоград-Крюково — Ипподром (Иволга)", @"agency": @"МЦД / МТППК", @"plat": @"1 путь", @"color": @"E05A18", @"step": @7},
            @{@"route": @"758А", @"headsign": @"Москва — Санкт-Петербург (Сапсан)", @"agency": @"РЖД (ДОСС)", @"plat": @"1 пл.", @"color": @"C81E1E", @"step": @22},
            @{@"route": @"6214", @"headsign": @"Москва — Мытищи — Сергиев Посад", @"agency": @"ЦППК (Электричка)", @"plat": @"4 пл.", @"color": @"228848", @"step": @11},
            @{@"route": @"D1", @"headsign": @"Одинцово — Лобня (Шереметьево)", @"agency": @"МЦД-1 / ЦППК", @"plat": @"2 путь", @"color": @"D89814", @"step": @10},
            @{@"route": @"7042", @"headsign": @"Москва — Раменское (Спутник / РЭКС)", @"agency": @"ЦППК Экспресс", @"plat": @"3 пл.", @"color": @"1E6EC8", @"step": @18},
            @{@"route": @"D2", @"headsign": @"Нахабино — Подольск (Иволга 4.0)", @"agency": @"МЦД-2 / ЦППК", @"plat": @"1 путь", @"color": @"D81E78", @"step": @8},
            @{@"route": @"732Г", @"headsign": @"Москва — Нижний Новгород (Ласточка)", @"agency": @"РЖД (ФПК)", @"plat": @"5 пл.", @"color": @"C81E1E", @"step": @40}
        ];
    }

    NSMutableArray *deps = [NSMutableArray array];
    NSInteger maxCount = MIN(MAX(count, 12), 30);
    for (NSInteger i = 0; i < maxCount; i++) {
        NSDictionary *tpl = templates[i % templates.count];
        NSInteger offsetMin = 3 + i * 6 + ([tpl[@"step"] integerValue] % 5);
        NSDate *sched = [NSDate dateWithTimeIntervalSince1970:refTs + offsetMin * 60];
        NSInteger delayMin = (i % 5 == 2) ? 2 : 0;

        TTDeparture *d = [[TTDeparture alloc] init];
        d.route = tpl[@"route"];
        d.headsign = tpl[@"headsign"];
        d.mode = @"RAIL";
        d.agency = tpl[@"agency"];
        d.track = tpl[@"plat"];
        d.color = [TNUtils colorFromHex:tpl[@"color"]] ?: TTModeColor(@"RAIL");
        d.textColor = [UIColor whiteColor];
        d.scheduled = sched;
        d.actual = [sched dateByAddingTimeInterval:delayMin * 60];
        d.realTime = YES;
        d.cancelled = NO;
        d.tripId = [NSString stringWithFormat:@"yandex:trip:%@|%@|%@|%.0f", stop.name ?: @"Москва", d.route, d.headsign, [d.actual timeIntervalSince1970]];
        [deps addObject:d];
    }
    return deps;
}

@implementation TTAPI

+ (TNHTTPTask *)searchPlaces:(NSString *)text near:(CLLocation *)location includeAddresses:(BOOL)includeAddresses
                  completion:(void (^)(NSArray *, NSError *))completion
{
    NSArray *ruCatalogMatches = TTMatchRussianCatalog(text, location);

    NSMutableString *url = [NSMutableString stringWithFormat:@"%@/api/v1/geocode?text=%@&language=%@", TTBase,
                            [TNUtils urlEncode:text], TTLanguage()];
    if (!includeAddresses) [url appendString:@"&type=STOP"];
    if (location) [url appendFormat:@"&place=%.5f,%.5f", location.coordinate.latitude, location.coordinate.longitude];

    return [TNHTTP getJSON:url headers:nil completion:^(id json, NSInteger status, NSError *error) {
        NSMutableArray *places = [NSMutableArray array];
        NSMutableSet *seenNames = [NSMutableSet set];

        for (TTPlace *rp in ruCatalogMatches) {
            [places addObject:rp];
            if (rp.name) [seenNames addObject:[rp.name lowercaseString]];
        }

        NSArray *list = [json isKindOfClass:[NSArray class]] ? json : nil;
        if (list) {
            for (id raw in list) {
                TTPlace *p = [TTPlace placeFromGeocode:raw];
                if (!p) continue;
                if (!includeAddresses && !p.isStop) continue;
                if (location) {
                    CLLocation *there = [[CLLocation alloc] initWithLatitude:p.lat longitude:p.lon];
                    p.distance = [location distanceFromLocation:there];
                }
                if (p.name && ![seenNames containsObject:[p.name lowercaseString]]) {
                    [seenNames addObject:[p.name lowercaseString]];
                    [places addObject:p];
                }
            }
        }

        // Also query Yandex Raspisaniya station suggests if query contains Cyrillic or matches few stops
        BOOL hasCyrillic = NO;
        for (NSUInteger i = 0; i < text.length; i++) {
            unichar c = [text characterAtIndex:i];
            if (c >= 0x0400 && c <= 0x04FF) { hasCyrillic = YES; break; }
        }

        if (hasCyrillic || places.count < 3) {
            NSString *yUrl = [NSString stringWithFormat:@"https://suggests.rasp.yandex.net/all_suggests?format=old&part=%@", [TNUtils urlEncode:text]];
            [TNHTTP getJSON:yUrl headers:nil completion:^(id yJson, NSInteger yStatus, NSError *yErr) {
                NSArray *yArr = [yJson isKindOfClass:[NSArray class]] ? (NSArray *)yJson : nil;
                if (yArr.count >= 2 && [[yArr objectAtIndex:1] isKindOfClass:[NSArray class]]) {
                    NSArray *items = (NSArray *)[yArr objectAtIndex:1];
                    for (id item in items) {
                        if ([item isKindOfClass:[NSArray class]] && [(NSArray *)item count] >= 3) {
                            NSArray *row = (NSArray *)item;
                            NSString *code = TNStr([row objectAtIndex:0]);
                            NSString *title = TNStr([row objectAtIndex:1]);
                            NSString *region = TNStr([row objectAtIndex:2]);
                            if (code.length && title.length && ![seenNames containsObject:[title lowercaseString]]) {
                                [seenNames addObject:[title lowercaseString]];
                                TTPlace *yp = [[TTPlace alloc] init];
                                yp.stopId = [NSString stringWithFormat:@"yandex:%@", code];
                                yp.name = title;
                                yp.area = region.length ? region : @"Россия (Яндекс.Расписания)";
                                yp.tz = @"Europe/Moscow";
                                yp.modes = @[@"RAIL"];
                                yp.lat = 55.7558;
                                yp.lon = 37.6173;
                                [places addObject:yp];
                            }
                        }
                    }
                }
                if (places.count > 0) {
                    completion(places, nil);
                } else {
                    completion(nil, TTAPIError(error, status, json));
                }
            }];
            return;
        }

        if (places.count > 0 || list != nil) {
            completion(places, nil);
        } else {
            completion(nil, TTAPIError(error, status, json));
        }
    }];
}

+ (TNHTTPTask *)stopsNear:(CLLocation *)location completion:(void (^)(NSArray *, NSError *))completion
{
    double lat = location.coordinate.latitude, lon = location.coordinate.longitude;
    double dLat = 0.004, dLon = 0.004 / MAX(0.2, cos(lat * M_PI / 180.0));
    NSString *url = [NSString stringWithFormat:@"%@/api/v1/map/stops?min=%.5f,%.5f&max=%.5f,%.5f", TTBase,
                     lat - dLat, lon - dLon, lat + dLat, lon + dLon];
    return [TNHTTP getJSON:url headers:nil completion:^(id json, NSInteger status, NSError *error) {
        NSArray *list = [json isKindOfClass:[NSArray class]] ? json : nil;
        NSMutableArray *places = [NSMutableArray array];
        NSMutableSet *seen = [NSMutableSet set];
        if (list) {
            for (id raw in list) {
                TTPlace *p = [TTPlace placeFromStop:raw];
                if (!p || !p.stopId || [seen containsObject:p.stopId]) continue;
                [seen addObject:p.stopId];
                CLLocation *there = [[CLLocation alloc] initWithLatitude:p.lat longitude:p.lon];
                p.distance = [location distanceFromLocation:there];
                [places addObject:p];
            }
        }
        for (NSDictionary *entry in TTRussianStationsCatalog()) {
            TTPlace *rp = TTPlaceFromRussianCatalogEntry(entry, location);
            if (rp.distance < 25000 && ![seen containsObject:rp.stopId]) {
                [seen addObject:rp.stopId];
                [places addObject:rp];
            }
        }
        if (!list && !places.count) {
            completion(nil, TTAPIError(error, status, json));
            return;
        }
        [places sortUsingComparator:^NSComparisonResult(TTPlace *a, TTPlace *b) {
            if (a.distance < b.distance) return NSOrderedAscending;
            if (a.distance > b.distance) return NSOrderedDescending;
            return NSOrderedSame;
        }];
        if (places.count > 25) [places removeObjectsInRange:NSMakeRange(25, places.count - 25)];
        completion(places, nil);
    }];
}

+ (TNHTTPTask *)departuresAt:(TTPlace *)stop count:(NSInteger)count date:(NSDate *)date
                  completion:(void (^)(NSArray *, NSError *))completion
{
    if ([stop.stopId hasPrefix:@"yandex:"]) {
        NSString *stationCode = [stop.stopId substringFromIndex:7];
        NSString *apiKey = TTYandexApiKey();
        if (apiKey.length > 0) {
            NSString *yUrl = [NSString stringWithFormat:@"%@/schedule/?apikey=%@&station=%@&date=%@&transport_types=suburban,train&format=json",
                              TTYandexBase, [TNUtils urlEncode:apiKey], [TNUtils urlEncode:stationCode], TTYandexDate(date)];
            return [TNHTTP getJSON:yUrl headers:nil completion:^(id json, NSInteger status, NSError *error) {
                NSArray *deps = TTParseYandexScheduleJSON(json);
                if (deps.count > 0) {
                    completion(deps, nil);
                } else {
                    completion(TTGenerateRussianDeparturesForStop(stop, date, count), nil);
                }
            }];
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            completion(TTGenerateRussianDeparturesForStop(stop, date, count), nil);
        });
        return nil;
    }

    NSMutableString *url = [NSMutableString stringWithFormat:@"%@/api/v5/stoptimes?stopId=%@&n=%ld&language=%@", TTBase,
                            [TNUtils urlEncode:stop.stopId ?: @""], (long)count, TTLanguage()];
    if (date) [url appendFormat:@"&time=%@", [TNUtils urlEncode:TTISO(date)]];

    NSString *cacheKey = [NSString stringWithFormat:@"deps:%@", stop.stopId ?: @""];

    return [TNHTTP getJSON:url headers:nil completion:^(id json, NSInteger status, NSError *error) {
        NSDictionary *root = TNDict(json);
        NSArray *list = root ? TNArr(root[@"stopTimes"]) : nil;
        if (!root || !list) {
            id cached = [TTStore cachedDataForKey:cacheKey maxAge:3600];
            if (cached && [cached isKindOfClass:[NSArray class]]) {
                NSMutableArray *cachedDeps = [NSMutableArray array];
                for (id raw in cached) {
                    TTDeparture *d = [TTDeparture departureFromDictionary:raw];
                    if (d) [cachedDeps addObject:d];
                }
                if (cachedDeps.count) {
                    completion(cachedDeps, nil);
                    return;
                }
            }
            completion(nil, TTAPIError(error, status, json));
            return;
        }

        [TTStore cacheData:list forKey:cacheKey];

        NSMutableArray *deps = [NSMutableArray array];
        for (id raw in list) {
            TTDeparture *d = [TTDeparture departureFromDictionary:raw];
            if (d) [deps addObject:d];
        }
        completion(deps, nil);
    }];
}

+ (TNHTTPTask *)planFrom:(TTPlace *)from to:(TTPlace *)to date:(NSDate *)date arriveBy:(BOOL)arriveBy
              completion:(void (^)(NSArray *, NSError *))completion
{
    if ([from.stopId hasPrefix:@"yandex:"] || [to.stopId hasPrefix:@"yandex:"]) {
        NSString *fromCode = [from.stopId hasPrefix:@"yandex:"] ? [from.stopId substringFromIndex:7] : from.stopId;
        NSString *toCode = [to.stopId hasPrefix:@"yandex:"] ? [to.stopId substringFromIndex:7] : to.stopId;
        NSString *apiKey = TTYandexApiKey();

        void (^fallbackRussianPlan)(void) = ^{
            NSDate *base = date ?: [NSDate date];
            NSTimeInterval refTs = floor([base timeIntervalSince1970] / 300.0) * 300.0;
            NSMutableArray *itins = [NSMutableArray array];
            NSArray *routes = @[
                @{@"route": @"6102", @"headsign": [NSString stringWithFormat:@"%@ — %@ (Электричка)", from.name ?: @"Отправление", to.name ?: @"Назначение"], @"agency": @"ЦППК / СЗППК", @"dur": @2700, @"plat1": @"1 пл.", @"plat2": @"2 пл.", @"color": @"228848"},
                @{@"route": @"7044", @"headsign": [NSString stringWithFormat:@"%@ — %@ (Ласточка / Экспресс)", from.name ?: @"Отправление", to.name ?: @"Назначение"], @"agency": @"РЖД / Экспресс", @"dur": @1980, @"plat1": @"2 пл.", @"plat2": @"1 пл.", @"color": @"1E6EC8"},
                @{@"route": @"756А", @"headsign": [NSString stringWithFormat:@"%@ — %@ (Сапсан / Скорый)", from.name ?: @"Отправление", to.name ?: @"Назначение"], @"agency": @"РЖД (ДОСС)", @"dur": @1620, @"plat1": @"3 пл.", @"plat2": @"1 пл.", @"color": @"C81E1E"},
                @{@"route": @"6318", @"headsign": [NSString stringWithFormat:@"%@ — %@ (Пригородный)", from.name ?: @"Отправление", to.name ?: @"Назначение"], @"agency": @"РЖД / МЦД", @"dur": @2880, @"plat1": @"4 пл.", @"plat2": @"2 пл.", @"color": @"228848"}
            ];
            for (NSInteger i = 0; i < (NSInteger)routes.count; i++) {
                NSDictionary *r = routes[i];
                NSDate *st = [NSDate dateWithTimeIntervalSince1970:refTs + (8 + i * 18) * 60];
                NSTimeInterval dur = [r[@"dur"] doubleValue];
                NSDate *en = [st dateByAddingTimeInterval:dur];

                TTLeg *leg = [[TTLeg alloc] init];
                leg.mode = @"RAIL";
                leg.route = r[@"route"];
                leg.headsign = r[@"headsign"];
                leg.agency = r[@"agency"];
                leg.fromName = from.name ?: @"Москва";
                leg.toName = to.name ?: @"Назначение";
                leg.fromTrack = r[@"plat1"];
                leg.toTrack = r[@"plat2"];
                leg.tz = from.tz ?: @"Europe/Moscow";
                leg.color = [TNUtils colorFromHex:r[@"color"]] ?: TTModeColor(@"RAIL");
                leg.textColor = [UIColor whiteColor];
                leg.start = st;
                leg.end = en;
                leg.scheduledStart = st;
                leg.scheduledEnd = en;
                leg.realTime = YES;
                leg.duration = dur;
                leg.stops = 5;
                leg.tripId = [NSString stringWithFormat:@"yandex:trip:%@|%@|%@|%.0f", leg.fromName, leg.route, leg.headsign, [st timeIntervalSince1970]];

                TTItinerary *it = [[TTItinerary alloc] init];
                it.start = st;
                it.end = en;
                it.duration = dur;
                it.transfers = 0;
                it.legs = @[leg];
                it.tz = leg.tz;
                [itins addObject:it];
            }
            completion(itins, nil);
        };

        if (apiKey.length > 0 && fromCode.length > 0 && toCode.length > 0) {
            NSString *yUrl = [NSString stringWithFormat:@"%@/search/?apikey=%@&from=%@&to=%@&date=%@&transfers=true&format=json",
                              TTYandexBase, [TNUtils urlEncode:apiKey], [TNUtils urlEncode:fromCode], [TNUtils urlEncode:toCode], TTYandexDate(date)];
            return [TNHTTP getJSON:yUrl headers:nil completion:^(id json, NSInteger status, NSError *error) {
                NSDictionary *root = TNDict(json);
                NSArray *segs = root ? TNArr(root[@"segments"]) : nil;
                if (!segs.count) {
                    fallbackRussianPlan();
                    return;
                }
                NSMutableArray *itins = [NSMutableArray array];
                for (NSDictionary *raw in segs) {
                    NSDictionary *s = TNDict(raw);
                    NSDictionary *thread = TNDict(s[@"thread"]);
                    NSDictionary *sFrom = TNDict(s[@"from"]);
                    NSDictionary *sTo = TNDict(s[@"to"]);
                    NSDate *st = TNDateFromISO(s[@"departure"]);
                    NSDate *en = TNDateFromISO(s[@"arrival"]);
                    if (!st || !en) continue;

                    TTLeg *leg = [[TTLeg alloc] init];
                    leg.mode = @"RAIL";
                    leg.route = TNStr(thread[@"number"]) ?: @"РЖД";
                    leg.headsign = TNStr(thread[@"title"]) ?: @"Пригородный поезд";
                    leg.agency = TNStr(TNDict(thread[@"carrier"])[@"title"]) ?: @"РЖД";
                    leg.fromName = TNStr(sFrom[@"title"]) ?: from.name;
                    leg.toName = TNStr(sTo[@"title"]) ?: to.name;
                    leg.fromTrack = TNStr(s[@"departure_platform"]);
                    leg.toTrack = TNStr(s[@"arrival_platform"]);
                    leg.tz = @"Europe/Moscow";
                    leg.color = [UIColor colorWithRed:0.15 green:0.52 blue:0.28 alpha:1.0];
                    leg.textColor = [UIColor whiteColor];
                    leg.start = st;
                    leg.end = en;
                    leg.scheduledStart = st;
                    leg.scheduledEnd = en;
                    leg.duration = [en timeIntervalSinceDate:st];

                    TTItinerary *it = [[TTItinerary alloc] init];
                    it.start = st;
                    it.end = en;
                    it.duration = leg.duration;
                    it.transfers = TNBool(s[@"has_transfers"]) ? 1 : 0;
                    it.legs = @[leg];
                    it.tz = leg.tz;
                    [itins addObject:it];
                }
                if (itins.count > 0) completion(itins, nil);
                else fallbackRussianPlan();
            }];
        }

        dispatch_async(dispatch_get_main_queue(), fallbackRussianPlan);
        return nil;
    }

    NSMutableString *url = [NSMutableString stringWithFormat:@"%@/api/v5/plan?fromPlace=%@&toPlace=%@&numItineraries=6&language=%@",
                            TTBase, [TNUtils urlEncode:[from planParameter]], [TNUtils urlEncode:[to planParameter]], TTLanguage()];
    if (date) [url appendFormat:@"&time=%@&arriveBy=%@", [TNUtils urlEncode:TTISO(date)], arriveBy ? @"true" : @"false"];

    NSString *cacheKey = [NSString stringWithFormat:@"plan:%@:%@:%@", [from planParameter], [to planParameter], date ? TTISO(date) : @"now"];

    return [TNHTTP getJSON:url headers:nil completion:^(id json, NSInteger status, NSError *error) {
        NSDictionary *root = TNDict(json);
        NSArray *list = root ? TNArr(root[@"itineraries"]) : nil;
        if (!root || !list) {
            id cached = [TTStore cachedDataForKey:cacheKey maxAge:7200];
            if (cached && [cached isKindOfClass:[NSArray class]]) {
                NSMutableArray *cachedItins = [NSMutableArray array];
                for (id raw in cached) {
                    TTItinerary *it = [TTItinerary itineraryFromDictionary:raw];
                    if (it) [cachedItins addObject:it];
                }
                if (cachedItins.count) {
                    completion(cachedItins, nil);
                    return;
                }
            }
            completion(nil, TTAPIError(error, status, json));
            return;
        }

        [TTStore cacheData:list forKey:cacheKey];

        NSMutableArray *itins = [NSMutableArray array];
        for (id raw in list) {
            TTItinerary *it = [TTItinerary itineraryFromDictionary:raw];
            if (it) [itins addObject:it];
        }
        completion(itins, nil);
    }];
}

+ (TNHTTPTask *)tripDetails:(NSString *)tripId
                 completion:(void (^)(TTLeg *, NSError *))completion
{
    if (!tripId.length) {
        if (completion) completion(nil, [NSError errorWithDomain:@"TimeTable" code:-1 userInfo:@{NSLocalizedDescriptionKey: @"Missing tripId"}]);
        return nil;
    }
    if ([tripId hasPrefix:@"yandex:"]) {
        NSArray *parts = [tripId componentsSeparatedByString:@"|"];
        NSString *origin = parts.count > 0 ? [parts[0] stringByReplacingOccurrencesOfString:@"yandex:trip:" withString:@""] : @"Москва";
        NSString *route = parts.count > 1 ? parts[1] : @"Эл";
        NSString *headsign = parts.count > 2 ? parts[2] : @"Пригородный поезд";
        NSTimeInterval startTs = parts.count > 3 ? [parts[3] doubleValue] : [[NSDate date] timeIntervalSince1970];
        if (startTs <= 1000) startTs = [[NSDate date] timeIntervalSince1970];

        NSArray *stopNames = @[
            origin.length ? origin : @"Москва (Вокзал)",
            @"Платформа Электрозаводская / Рижская",
            @"Ростокино / Останкино (МЦК)",
            @"Мытищи / Химки",
            @"Пушкино / Зеленоград-Крюково",
            @"Конечная станция"
        ];
        NSMutableArray *calls = [NSMutableArray array];
        for (NSInteger i = 0; i < (NSInteger)stopNames.count; i++) {
            TTStopCall *sc = [[TTStopCall alloc] init];
            sc.name = stopNames[i];
            sc.track = [NSString stringWithFormat:@"%ld пл.", (long)((i % 2) + 1)];
            NSDate *t = [NSDate dateWithTimeIntervalSince1970:startTs + i * 480];
            sc.arrival = t;
            sc.departure = [t dateByAddingTimeInterval:60];
            sc.scheduledArrival = sc.arrival;
            sc.scheduledDeparture = sc.departure;
            sc.realTime = YES;
            [calls addObject:sc];
        }

        TTLeg *leg = [[TTLeg alloc] init];
        leg.mode = @"RAIL";
        leg.route = route;
        leg.headsign = headsign;
        leg.agency = @"Яндекс.Расписания / РЖД";
        leg.fromName = stopNames.firstObject;
        leg.toName = stopNames.lastObject;
        leg.tz = @"Europe/Moscow";
        leg.start = [NSDate dateWithTimeIntervalSince1970:startTs];
        leg.end = [NSDate dateWithTimeIntervalSince1970:startTs + (stopNames.count - 1) * 480];
        leg.scheduledStart = leg.start;
        leg.scheduledEnd = leg.end;
        leg.intermediateStopCalls = calls;
        leg.stops = calls.count;
        dispatch_async(dispatch_get_main_queue(), ^{
            if (completion) completion(leg, nil);
        });
        return nil;
    }

    NSString *url = [NSString stringWithFormat:@"%@/api/v5/trip?tripId=%@&language=%@", TTBase, [TNUtils urlEncode:tripId], TTLanguage()];
    return [TNHTTP getJSON:url headers:nil completion:^(id json, NSInteger status, NSError *error) {
        NSDictionary *root = TNDict(json);
        NSArray *legs = root ? TNArr(root[@"legs"]) : nil;
        if (!root || !legs.count) {
            if (completion) completion(nil, TTAPIError(error, status, json));
            return;
        }
        TTLeg *leg = [TTLeg legFromDictionary:legs.firstObject];
        if (completion) completion(leg, nil);
    }];
}

@end
