#import "TTStore.h"
#import "TNCommon.h"

NSString * const TTFavoritesDidChangeNotification = @"TTFavoritesDidChangeNotification";
NSString * const TTHistoryDidChangeNotification = @"TTHistoryDidChangeNotification";

static NSString * const TTFavoritesKey = @"favoriteStops";
static NSString * const TTRecentStopsKey = @"recentStops";
static NSString * const TTRecentJourneysKey = @"recentJourneys";
static NSString * const TTCacheDictKey = @"ttCacheDict";

@implementation TTStore

+ (NSArray *)favorites
{
    NSMutableArray *list = [NSMutableArray array];
    for (id raw in TNArr([[NSUserDefaults standardUserDefaults] objectForKey:TTFavoritesKey])) {
        TTPlace *p = [TTPlace placeFromStored:raw];
        if (p) [list addObject:p];
    }
    return list;
}

+ (NSInteger)indexOf:(TTPlace *)place in:(NSArray *)stored
{
    for (NSUInteger i = 0; i < stored.count; i++) {
        NSDictionary *d = TNDict(stored[i]);
        if (place.stopId.length ? [TNStr(d[@"stopId"]) isEqualToString:place.stopId] : NO) return (NSInteger)i;
    }
    return -1;
}

+ (BOOL)isFavorite:(TTPlace *)place
{
    if (!place.stopId.length) return NO;
    NSArray *stored = TNArr([[NSUserDefaults standardUserDefaults] objectForKey:TTFavoritesKey]);
    return [self indexOf:place in:stored] >= 0;
}

+ (BOOL)toggleFavorite:(TTPlace *)place
{
    if (!place.stopId.length) return NO;
    NSMutableArray *stored = [TNArr([[NSUserDefaults standardUserDefaults] objectForKey:TTFavoritesKey]) mutableCopy];
    if (!stored) stored = [NSMutableArray array];
    NSInteger index = [self indexOf:place in:stored];
    BOOL now;
    if (index >= 0) { [stored removeObjectAtIndex:(NSUInteger)index]; now = NO; }
    else { [stored addObject:[place storedDictionary]]; now = YES; }
    [[NSUserDefaults standardUserDefaults] setObject:stored forKey:TTFavoritesKey];
    [[NSUserDefaults standardUserDefaults] synchronize];
    [[NSNotificationCenter defaultCenter] postNotificationName:TTFavoritesDidChangeNotification object:nil];
    return now;
}

#pragma mark - Recent History

+ (NSArray *)recentStops
{
    NSMutableArray *list = [NSMutableArray array];
    for (id raw in TNArr([[NSUserDefaults standardUserDefaults] objectForKey:TTRecentStopsKey])) {
        TTPlace *p = [TTPlace placeFromStored:raw];
        if (p) [list addObject:p];
    }
    return list;
}

+ (void)addRecentStop:(TTPlace *)place
{
    if (!place.stopId.length && !place.name.length) return;
    NSMutableArray *stored = [TNArr([[NSUserDefaults standardUserDefaults] objectForKey:TTRecentStopsKey]) mutableCopy];
    if (!stored) stored = [NSMutableArray array];

    for (NSInteger i = (NSInteger)stored.count - 1; i >= 0; i--) {
        NSDictionary *d = TNDict(stored[i]);
        if (place.stopId.length && [TNStr(d[@"stopId"]) isEqualToString:place.stopId]) {
            [stored removeObjectAtIndex:(NSUInteger)i];
        } else if (!place.stopId.length && [TNStr(d[@"name"]) isEqualToString:place.name]) {
            [stored removeObjectAtIndex:(NSUInteger)i];
        }
    }

    [stored insertObject:[place storedDictionary] atIndex:0];
    if (stored.count > 10) [stored removeObjectsInRange:NSMakeRange(10, stored.count - 10)];

    [[NSUserDefaults standardUserDefaults] setObject:stored forKey:TTRecentStopsKey];
    [[NSUserDefaults standardUserDefaults] synchronize];
    [[NSNotificationCenter defaultCenter] postNotificationName:TTHistoryDidChangeNotification object:nil];
}

+ (void)clearRecentStops
{
    [[NSUserDefaults standardUserDefaults] removeObjectForKey:TTRecentStopsKey];
    [[NSUserDefaults standardUserDefaults] synchronize];
    [[NSNotificationCenter defaultCenter] postNotificationName:TTHistoryDidChangeNotification object:nil];
}

+ (NSArray *)recentJourneys
{
    return TNArr([[NSUserDefaults standardUserDefaults] objectForKey:TTRecentJourneysKey]);
}

+ (void)addRecentJourneyFrom:(TTPlace *)from to:(TTPlace *)to
{
    if (!from || !to) return;
    NSMutableArray *stored = [TNArr([[NSUserDefaults standardUserDefaults] objectForKey:TTRecentJourneysKey]) mutableCopy];
    if (!stored) stored = [NSMutableArray array];

    for (NSInteger i = (NSInteger)stored.count - 1; i >= 0; i--) {
        NSDictionary *item = TNDict(stored[i]);
        NSDictionary *f = TNDict(item[@"from"]);
        NSDictionary *t = TNDict(item[@"to"]);
        BOOL sameFrom = (from.stopId.length && [TNStr(f[@"stopId"]) isEqualToString:from.stopId]) || [TNStr(f[@"name"]) isEqualToString:from.name];
        BOOL sameTo = (to.stopId.length && [TNStr(t[@"stopId"]) isEqualToString:to.stopId]) || [TNStr(t[@"name"]) isEqualToString:to.name];
        if (sameFrom && sameTo) {
            [stored removeObjectAtIndex:(NSUInteger)i];
        }
    }

    NSDictionary *pair = @{ @"from": [from storedDictionary], @"to": [to storedDictionary] };
    [stored insertObject:pair atIndex:0];
    if (stored.count > 10) [stored removeObjectsInRange:NSMakeRange(10, stored.count - 10)];

    [[NSUserDefaults standardUserDefaults] setObject:stored forKey:TTRecentJourneysKey];
    [[NSUserDefaults standardUserDefaults] synchronize];
}

#pragma mark - Data Saver Offline Cache

+ (void)cacheData:(id)jsonObject forKey:(NSString *)key
{
    if (!key.length || !jsonObject) return;
    NSMutableDictionary *cache = [TNDict([[NSUserDefaults standardUserDefaults] objectForKey:TTCacheDictKey]) mutableCopy];
    if (!cache) cache = [NSMutableDictionary dictionary];

    cache[key] = @{
        @"time": @([[NSDate date] timeIntervalSince1970]),
        @"data": jsonObject
    };

    // Keep cache reasonable (max 40 items)
    if (cache.count > 40) {
        NSArray *keys = [cache.allKeys sortedArrayUsingComparator:^NSComparisonResult(NSString *k1, NSString *k2) {
            NSDictionary *d1 = TNDict([cache objectForKey:k1]);
            NSDictionary *d2 = TNDict([cache objectForKey:k2]);
            double t1 = [[d1 objectForKey:@"time"] doubleValue];
            double t2 = [[d2 objectForKey:@"time"] doubleValue];
            if (t1 < t2) return NSOrderedAscending;
            if (t1 > t2) return NSOrderedDescending;
            return NSOrderedSame;
        }];
        for (NSUInteger i = 0; i < 10 && i < keys.count; i++) {
            [cache removeObjectForKey:keys[i]];
        }
    }

    [[NSUserDefaults standardUserDefaults] setObject:cache forKey:TTCacheDictKey];
    [[NSUserDefaults standardUserDefaults] synchronize];
}

+ (id)cachedDataForKey:(NSString *)key maxAge:(NSTimeInterval)maxAge
{
    if (!key.length) return nil;
    NSDictionary *cache = TNDict([[NSUserDefaults standardUserDefaults] objectForKey:TTCacheDictKey]);
    NSDictionary *item = TNDict(cache[key]);
    if (!item) return nil;

    double saved = [item[@"time"] doubleValue];
    double now = [[NSDate date] timeIntervalSince1970];
    if (now - saved > maxAge) return nil;

    return item[@"data"];
}

@end
