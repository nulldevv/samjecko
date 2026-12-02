#import "STServices.h"
#import "STCM.h"
#import <sys/stat.h>

NSString *STID(NSDictionary *g)
{
    return STNStr(g[@"appid"]) ?: STNStr(g[@"id"]) ?: @"";
}
NSString *STSID(void)
{
    return [STAccounts active][@"steamid"] ?: @"guest";
}
NSString *STSIDFromAccount(id a)
{
    return [NSString stringWithFormat:@"%llu", 76561197960265728ULL +
                                                   strtoull([[a description] UTF8String] ?: "0", NULL, 10)];
}
NSString *STSafeURL(NSString *s)
{
    if (![s isKindOfClass:[NSString class]])
        return nil;
    NSURL *u = [NSURL URLWithString:s];
    NSString *host = u.host.lowercaseString;
    if ([u.scheme.lowercaseString isEqualToString:@"http"] &&
        ([host hasSuffix:@".steamstatic.com"] || [host isEqualToString:@"steamcdn-a.akamaihd.net"]))
        s = [@"https" stringByAppendingString:[s substringFromIndex:4]];
    u = [NSURL URLWithString:s];
    return [u.scheme.lowercaseString isEqualToString:@"https"] && u.host.length ? s : nil;
}
NSString *STDate(double ts)
{
    if (ts <= 0)
        return @"";
    NSDateFormatter *f = [NSDateFormatter new];
    f.dateStyle = NSDateFormatterMediumStyle;
    return [f stringFromDate:[NSDate dateWithTimeIntervalSince1970:ts]];
}
NSString *STMoney(NSDictionary *g)
{
    if ([g[@"is_free"] boolValue] || [g[@"is_free_to_play"] boolValue])
        return STText(@"Free", @"Zdarma");
    NSDictionary *p = STNDict(g[@"price_overview"]) ?: STNDict(g[@"price"]);
    NSString *formatted = STNStr(p[@"final_formatted"]) ?: STNStr(g[@"formatted_price"]);
    if (formatted.length)
        return formatted;
    id n = p[@"final"] ?: g[@"final_price"];
    NSString *cc = STNStr(p[@"currency"]) ?: STNStr(g[@"currency"]);
    if (n && cc.length)
    {
        NSNumberFormatter *f = [NSNumberFormatter new];
        f.numberStyle = NSNumberFormatterCurrencyStyle;
        f.currencyCode = cc;
        return [f stringFromNumber:@([n doubleValue] / 100.)];
    }
    return STText(@"Price unavailable", @"Cena není dostupná");
}
static NSError *STServiceError(NSInteger code, NSString *text)
{
    return ALMakeError(
        code, text ?: STText(@"Steam could not complete this request.", @"Steam nemohl dokončit požadavek."));
}
static NSDictionary *STContext(void)
{
    return @{@"language" : STLanguage(), @"country_code" : STCountry(), @"steam_realm" : @1};
}
static NSDictionary *STRequestData(void)
{
    return @{
        @"include_assets" : @YES,
        @"include_platforms" : @YES,
        @"include_release" : @YES,
        @"include_basic_info" : @YES,
        @"include_tag_count" : @10,
        @"include_reviews" : @YES,
        @"include_best_purchase_option" : @YES
    };
}
NSDictionary *STNormalizeItem(NSDictionary *s)
{
    if (!s)
        return nil;
    NSMutableDictionary *g = [s mutableCopy];
    g[@"id"] = [s[@"appid"] longLongValue]>0 && [s[@"item_type"] integerValue]==0 ? STNStr(s[@"appid"]) : STNStr(s[@"id"]) ?: @"";
    NSDictionary *a = STNDict(s[@"assets"]), *p = STNDict(s[@"best_purchase_option"]);
    NSString *prefix = STNStr(a[@"asset_url_format"]);
    NSString *header = STNStr(a[@"header"]) ?: STNStr(a[@"main_capsule"]);
    if (header.length && ![header hasPrefix:@"http"])
    {
        if (prefix.length)
        {
            header = [prefix stringByReplacingOccurrencesOfString:@"${FILENAME}" withString:header];
            if (![header hasPrefix:@"http"])
                header = [@"https://shared.akamai.steamstatic.com/store_item_assets/"
                    stringByAppendingString:header];
        }
        else
            header =
                [@"https://shared.akamai.steamstatic.com/store_item_assets/" stringByAppendingString:header];
    }
    if (header.length)
        g[@"header_image"] = header;
    NSString *small = STNStr(a[@"small_capsule"]);
    if (small.length && prefix.length)
    {
        small = [prefix stringByReplacingOccurrencesOfString:@"${FILENAME}" withString:small];
        if (![small hasPrefix:@"http"])
            small =
                [@"https://shared.akamai.steamstatic.com/store_item_assets/" stringByAppendingString:small];
        g[@"tiny_image"] = small;
    }

    if (p)
    {
        g[@"formatted_price"] = STNStr(p[@"formatted_final_price"]) ?: @"";
        g[@"discount_percent"] = p[@"discount_pct"] ?: @0;
        g[@"packageid"] = p[@"packageid"] ?: @0;
        g[@"final_price"] = p[@"final_price_in_cents"] ?: @0;
    }
    if (s[@"is_free"])
        g[@"is_free"] = s[@"is_free"];
    if (!g[@"name"])
        g[@"name"] = [@"Steam #" stringByAppendingString:g[@"id"]];
    return g;
}

@implementation STData
+ (NSString *)root
{
    NSString *p = [[ALUtils cachesPath] stringByAppendingPathComponent:@"SteamData"];
    [[NSFileManager defaultManager] createDirectoryAtPath:p
                              withIntermediateDirectories:YES
                                               attributes:@{NSFilePosixPermissions : @0700}
                                                    error:NULL];
    return p;
}
+ (NSString *)key:(NSString *)key
{
    return [NSString stringWithFormat:@"%@-%@", STSID(), key];
}
+ (NSString *)path:(NSString *)key
{
    return [[self root]
        stringByAppendingPathComponent:[[ALUtils sha1:[NSString stringWithFormat:@"%@|%@|%@", [self key:key],
                                                                                 STLanguage(), STCountry()]]
                                           stringByAppendingString:@".json"]];
}
+ (NSDictionary *)entry:(NSString *)key
{
    return STNDict([ALUtils JSONObjectFromData:[NSData dataWithContentsOfFile:[self path:key]]]);
}
+ (id)cached:(NSString *)key
{
    return [self entry:key][@"value"];
}
+ (NSDate *)cacheDate:(NSString *)key
{
    NSDictionary *e = [self entry:key];
    return e ? [NSDate dateWithTimeIntervalSince1970:[e[@"time"] doubleValue]] : nil;
}
+ (void)cache:(id)value key:(NSString *)key
{
    if (!value || ![NSJSONSerialization isValidJSONObject:@{@"value" : value}])
        return;
    NSData *data =
        [ALUtils JSONDataFromObject:@{@"time" : @([[NSDate date] timeIntervalSince1970]), @"value" : value}];
    NSString *p = [self path:key];
    [data writeToFile:p atomically:YES];
    [[NSFileManager defaultManager] setAttributes:@{NSFilePosixPermissions : @0600}
                                     ofItemAtPath:p
                                            error:NULL];
}
+ (id)value:(NSString *)key fallback:(id)fallback
{
    return [[NSUserDefaults standardUserDefaults] objectForKey:[self key:key]] ?: fallback;
}
+ (void)setValue:(id)value key:(NSString *)key
{
    NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
    if (value)
        [d setObject:value forKey:[self key:key]];
    else
        [d removeObjectForKey:[self key:key]];
    [d synchronize];
    [[NSNotificationCenter defaultCenter] postNotificationName:@"SteamDataChanged" object:key];
}
+ (NSArray *)favorites
{
    return STNArr([self value:@"favorites" fallback:@[]]) ?: @[];
}
+ (void)toggleFavorite:(NSString *)appid
{
    NSMutableArray *a = [[self favorites] mutableCopy];
    if ([a containsObject:appid])
        [a removeObject:appid];
    else
        [a addObject:appid];
    [self setValue:a key:@"favorites"];
}
+ (NSDictionary *)collections
{
    return STNDict([self value:@"collections" fallback:@{}]) ?: @{};
}
+ (void)setCollection:(NSString *)name appids:(NSArray *)ids
{
    name = [name stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (!name.length)
        return;
    NSMutableDictionary *c = [[self collections] mutableCopy];
    c[name] = ids ?: @[];
    [self setValue:c key:@"collections"];
}
+ (void)deleteCollection:(NSString *)name
{
    NSMutableDictionary *c = [[self collections] mutableCopy];
    [c removeObjectForKey:name];
    [self setValue:c key:@"collections"];
}
+ (NSString *)imagePath:(NSString *)url
{
    return
        [[self root] stringByAppendingPathComponent:[[ALUtils sha1:url] stringByAppendingString:@".image"]];
}
+ (BOOL)lowData
{
    return [[NSUserDefaults standardUserDefaults] boolForKey:@"SteamLowData"];
}
+ (void)pruneImages
{
    NSString *root = [self root];
    NSUInteger cap = ([self lowData] ? 20 : 80) * 1024 * 1024;
    static dispatch_queue_t queue;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        queue = dispatch_queue_create("steamie.image.prune", DISPATCH_QUEUE_SERIAL);
    });
    dispatch_async(queue, ^{
        NSMutableArray *files = [NSMutableArray array];
        unsigned long long size = 0;
        NSFileManager *fm = [NSFileManager defaultManager];
        for (NSString *name in [fm contentsOfDirectoryAtPath:root error:NULL])
            if ([name hasSuffix:@".image"])
            {
                NSString *p = [root stringByAppendingPathComponent:name];
                NSDictionary *a = [fm attributesOfItemAtPath:p error:NULL];
                unsigned long long n = [a fileSize];
                size += n;
                [files addObject:@{
                    @"path" : p,
                    @"size" : @(n),
                    @"date" : a[NSFileModificationDate] ?: [NSDate distantPast]
                }];
            }
        if (size <= cap)
            return;
        [files sortUsingComparator:^NSComparisonResult(NSDictionary *a, NSDictionary *b) {
            return [a[@"date"] compare:b[@"date"]];
        }];
        for (NSDictionary *file in files)
        {
            [fm removeItemAtPath:file[@"path"] error:NULL];
            size -= [file[@"size"] unsignedLongLongValue];
            if (size <= cap)
                break;
        }
    });
}
+ (void)clearCache
{
    NSString *root = [self root];
    for (NSString *file in [[NSFileManager defaultManager] contentsOfDirectoryAtPath:root error:NULL])
        if ([file hasSuffix:@".json"] || [file hasSuffix:@".image"])
            [[NSFileManager defaultManager] removeItemAtPath:[root stringByAppendingPathComponent:file]
                                                       error:NULL];
}
+ (void)cacheUsage:(void (^)(unsigned long long))c
{
    NSString *root = [self root];
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        unsigned long long n = 0;
        for (NSString *f in [[NSFileManager defaultManager] contentsOfDirectoryAtPath:root error:NULL])
            n += [[[NSFileManager defaultManager]
                attributesOfItemAtPath:[root stringByAppendingPathComponent:f]
                                 error:NULL] fileSize];
        dispatch_async(dispatch_get_main_queue(), ^{
            c(n);
        });
    });
}
@end

@interface STFriendsXML : NSObject <NSXMLParserDelegate>
@property(nonatomic, strong) NSMutableArray *ids;
@property(nonatomic, strong) NSMutableString *text;
@end
@implementation STFriendsXML
- (void)parser:(NSXMLParser *)p
    didStartElement:(NSString *)e
       namespaceURI:(NSString *)n
      qualifiedName:(NSString *)q
         attributes:(NSDictionary *)a
{
    self.text = [NSMutableString string];
}
- (void)parser:(NSXMLParser *)p foundCharacters:(NSString *)s
{
    [self.text appendString:s];
}
- (void)parser:(NSXMLParser *)p
    didEndElement:(NSString *)e
     namespaceURI:(NSString *)n
    qualifiedName:(NSString *)q
{
    NSString *s =
        [self.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if ([e isEqualToString:@"friend"] && s.length == 17)
        [self.ids addObject:s];
}
@end

@implementation STServices
+ (STNHTTPTask *)request:(NSString *)service
                  method:(NSString *)method
                 version:(NSInteger)version
                  fields:(NSDictionary *)fields
                    auth:(BOOL)auth
                   write:(BOOL)write
              completion:(STResult)c
{
    STNHTTPTask *outer = [STNHTTPTask new];
    NSString *sid = STSID();
    void (^begin)(id, NSError *) = ^(id token, NSError *e) {
        if (outer.isCancelled)
            return;
        if (e)
        {
            c(nil, e);
            return;
        }
        NSString *json = [[NSString alloc] initWithData:[ALUtils JSONDataFromObject:fields ?: @{}]
                                               encoding:NSUTF8StringEncoding];
        NSMutableArray *pairs = [NSMutableArray array];
        if ([service hasSuffix:@"Service"])
            [pairs addObject:[@"input_json=" stringByAppendingString:[ALUtils urlEncode:json]]];
        else
            for (NSString *key in fields)
            {
                id value = fields[key];
                NSString *v = STNArr(value) ? [value componentsJoinedByString:@","] : [value description];
                [pairs addObject:[NSString stringWithFormat:@"%@=%@", [ALUtils urlEncode:key],
                                                            [ALUtils urlEncode:v]]];
            }
        if (auth)
            [pairs addObject:[@"access_token=" stringByAppendingString:[ALUtils urlEncode:token]]];
        NSString *form = [pairs componentsJoinedByString:@"&"];
        NSString *base = [NSString
            stringWithFormat:@"https://api.steampowered.com/%@/%@/v%ld/", service, method, (long)version];
        // This read method is POST-only in Steam's WebAPI.
        BOOL post = write || [method isEqualToString:@"GetCommentThread"];
        NSString *url = post ? base : [base stringByAppendingFormat:@"?%@", form];
        STNHTTPTask *inner = [STNHTTP
               request:post ? @"POST" : @"GET"
                   url:url
               headers:@{
                   @"Content-Type" : @"application/x-www-form-urlencoded",
                   @"Origin" : ([service rangeOfString:@"Store"].location != NSNotFound ||
                                [service rangeOfString:@"Wishlist"].location != NSNotFound ||
                                [service rangeOfString:@"Cart"].location != NSNotFound)
                       ? @"https://store.steampowered.com"
                       : @"https://steamcommunity.com",
                   @"User-Agent" : @"Steamie/0.2 (iOS)"
               }
                  body:post ? [form dataUsingEncoding:NSUTF8StringEncoding] : nil
               retries:write ? 0 : 1
            completion:^(NSInteger status, NSData *data, NSDictionary *headers, NSError *err) {
                outer.cancelBlock = nil;
                if (outer.isCancelled)
                    return;
                if (auth && ![sid isEqualToString:STSID()])
                {
                    c(nil, STServiceError(-25, STText(@"Account changed. Refresh this page.",
                                                      @"Účet se změnil. Obnov stránku.")));
                    return;
                }
                NSDictionary *j = STNDict([ALUtils JSONObjectFromData:data]);
                NSInteger result = [headers[@"x-eresult"] integerValue];
                if (!err && (status < 200 || status >= 300 || (result && result != 1)))
                    err = STServiceError(
                        result ?: status,
                        [NSString stringWithFormat:
                                      STText(@"Steam rejected %@ (%ld). Your account may not have access.",
                                             @"Steam odmítl %@ (%ld). Účet nemusí mít potřebný přístup."),
                                      method, (long)(result ?: status)]);
                id r = j[@"response"] ?: j;
                if (!err && !r)
                    err = STServiceError(-26, STText(@"Steam returned an unreadable response.",
                                                     @"Steam vrátil nečitelnou odpověď."));
                c(r, err);
            }];
        outer.cancelBlock = ^{
            [inner cancel];
        };
    };
    if (auth)
        [STAccounts token:begin];
    else
        begin(nil, nil);
    return outer;
}
+ (STNHTTPTask *)call:(NSString *)s
               method:(NSString *)m
               fields:(NSDictionary *)f
                 auth:(BOOL)a
                write:(BOOL)w
           completion:(STResult)c
{
    if ([s isEqualToString:@"ChatRoom"])
        return [STCM call:m fields:f completion:c];
    return [self request:[NSString stringWithFormat:@"I%@Service", s]
                  method:m
                 version:1
                  fields:f
                    auth:a
                   write:w
              completion:c];
}
+ (STNHTTPTask *)legacy:(NSString *)s
                 method:(NSString *)m
                version:(NSInteger)v
                 fields:(NSDictionary *)f
                   auth:(BOOL)a
             completion:(STResult)c
{
    return [self request:s method:m version:v fields:f auth:a write:NO completion:c];
}
+ (STNHTTPTask *)catalog:(NSArray *)ids completion:(STResult)c
{
    NSMutableArray *input = [NSMutableArray array];
    for (id x in ids)
    {
        NSDictionary *d = STNDict(x);
        [input addObject:d ?: @{@"appid" : @([x longLongValue])}];
        if (input.count >= 100)
            break;
    }
    NSMutableDictionary *request = [STRequestData() mutableCopy];
    if (input.count == 1 && STNDict(input[0])[@"appid"])
    {
        request[@"include_screenshots"] = @YES;
        request[@"include_trailers"] = @YES;
    }
    return [self call:@"StoreBrowse"
               method:@"GetItems"
               fields:@{@"ids" : input, @"context" : STContext(), @"data_request" : request}
                 auth:NO
                write:NO
           completion:^(id raw, NSError *e) {
               NSDictionary *r = STNDict(raw);
               NSMutableArray *items = [NSMutableArray array];
               for (NSDictionary *s in STNArr(r[@"store_items"]))
                   [items addObject:STNormalizeItem(s)];
               c(items, e);
           }];
}
+ (STNHTTPTask *)store:(NSString *)section
                 query:(NSString *)query
               filters:(NSDictionary *)f
                  page:(NSUInteger)page
            completion:(STResult)c
{
    BOOL advanced = query.length || [f[@"tag"] integerValue] > 0 || [f[@"free"] boolValue];
    if (!advanced)
    {
        return [STAPI store:nil
                 completion:^(id raw, NSError *e) {
                     NSMutableArray *a = [NSMutableArray array];
                     for (NSDictionary *g in STNArr(raw))
                         if (!section.length || [g[@"section"] isEqualToString:section])
                             [a addObject:g];
                     c(@{@"items" : a, @"more" : @NO}, e);
                 }];
    }
    NSMutableDictionary *filter =
        [@{@"type_filters" : @{@"include_apps" : @YES, @"include_games" : @YES}} mutableCopy];
    if ([section isEqualToString:@"coming_soon"])
        filter[@"coming_soon_only"] = @YES;
    if ([f[@"free"] boolValue])
        filter[@"price_filters"] = @{@"only_free_items" : @YES};
    if ([f[@"tag"] integerValue] > 0)
        filter[@"tagids_must_match"] = @[ @{@"tagids" : @[ f[@"tag"] ]} ];
    NSDictionary *fields =
        query.length
            ? @{
                  @"query_name" : @"SteamieSearch",
                  @"search_term" : query,
                  @"max_results" : @50,
                  @"context" : STContext(),
                  @"data_request" : STRequestData(),
                  @"filters" : filter
              }
            : @{
                  @"query_name" : @"SteamieTags",
                  @"query" : @{@"start" : @(page * 30), @"count" : @30, @"sort" : @0, @"filters" : filter},
                  @"context" : STContext(),
                  @"data_request" : STRequestData()
              };
    return [self call:@"StoreQuery"
               method:query.length ? @"SearchSuggestions" : @"Query"
               fields:fields
                 auth:[STAccounts active] != nil
                write:NO
           completion:^(id raw, NSError *e) {
               NSDictionary *r = STNDict(raw);
               NSMutableArray *a = [NSMutableArray array];
               for (NSDictionary *g in STNArr(r[@"store_items"]))
                   [a addObject:STNormalizeItem(g)];
               if (e && query.length && [f[@"tag"] integerValue] == 0)
               {
                   [STAPI store:query
                       completion:^(id list, NSError *error) {
                           c(@{@"items" : STNArr(list) ?: @[], @"more" : @NO}, error);
                       }];
                   return;
               }
               c(
                   @{
                       @"items" : a,
                       @"more" : @(!query.length && a.count == 30),
                       @"metadata" : r[@"metadata"] ?: @{}
                   },
                   e);
           }];
}
+ (STNHTTPTask *)details:(NSString *)appid completion:(STResult)c
{
    return [STAPI details:appid
               completion:^(id value, NSError *e) {
                   NSString *key = [@"detail-" stringByAppendingString:appid];
                   if (value && !e)
                       [STData cache:value key:key];
                   c(value ?: [STData cached:key], e);
               }];
}
+ (STNHTTPTask *)library:(NSString *)steamid completion:(STResult)c
{
    NSString *sid = steamid ?: STSID();
    NSString *key = [@"library-" stringByAppendingString:sid];
    return [self call:@"Player"
               method:@"GetOwnedGames"
               fields:@{
                   @"steamid" : sid,
                   @"include_appinfo" : @YES,
                   @"include_played_free_games" : @YES,
                   @"language" : STLanguage()
               }
                 auth:YES
                write:NO
           completion:^(id raw, NSError *e) {
               NSDictionary *r = STNDict(raw);
               NSArray *a = STNArr(r[@"games"]);
               if (!a && r[@"game_count"])
                   a = @[];
               if (!e && !a)
                   e = STServiceError(-26, STText(@"This library is private or unavailable.",
                                                  @"Knihovna je soukromá nebo nedostupná."));
               if (a && !e)
                   [STData cache:a key:key];
               c(a ?: [STData cached:key], e);
           }];
}
+ (void)wishlistPage:(NSUInteger)page
                 sid:(NSString *)sid
               items:(NSMutableArray *)items
                task:(STNHTTPTask *)outer
          completion:(STResult)c
{
    if (outer.isCancelled)
        return;
    STNHTTPTask *inner = [self
              call:@"Wishlist"
            method:@"GetWishlistSortedFiltered"
            fields:@{
                @"steamid" : sid,
                @"context" : STContext(),
                @"data_request" : STRequestData(),
                @"start_index" : @(page * 100),
                @"page_size" : @100
            }
              auth:YES
             write:NO
        completion:^(id raw, NSError *e) {
            if (outer.isCancelled)
                return;
            NSDictionary *r = STNDict(raw);
            NSArray *rows = STNArr(r[@"items"]) ?: @[];
            if (e)
            {
                outer.cancelBlock = nil;
                c(items.count ? items : [STData cached:[@"wishlist-" stringByAppendingString:sid]], e);
                return;
            }
            NSMutableSet *seen = [NSMutableSet set];
            for (NSDictionary *g in items)
                [seen addObject:STID(g)];
            NSUInteger added = 0;
            for (NSDictionary *row in rows)
            {
                NSMutableDictionary *g = [STNormalizeItem(STNDict(row[@"store_item"]) ?: row) mutableCopy];
                if (row[@"appid"])
                    g[@"id"] = STNStr(row[@"appid"]);
                NSString *gid = STID(g);
                if (gid.length && ![seen containsObject:gid])
                {
                    [items addObject:g];
                    [seen addObject:gid];
                    added++;
                }
            }
            if (rows.count == 100 && added && page < 49)
            {
                [self wishlistPage:page + 1 sid:sid items:items task:outer completion:c];
                return;
            }
            outer.cancelBlock = nil;
            [STData cache:items key:[@"wishlist-" stringByAppendingString:sid]];
            c(items, nil);
        }];
    outer.cancelBlock = ^{
        [inner cancel];
    };
}
+ (STNHTTPTask *)wishlist:(NSString *)steamid completion:(STResult)c
{
    STNHTTPTask *outer = [STNHTTPTask new];
    [self wishlistPage:0 sid:steamid ?: STSID() items:[NSMutableArray array] task:outer completion:c];
    return outer;
}
+ (STNHTTPTask *)setWishlist:(NSString *)appid present:(BOOL)present completion:(STResult)c
{
    return [self call:@"Wishlist"
               method:present ? @"AddToWishlist" : @"RemoveFromWishlist"
               fields:@{@"appid" : @([appid integerValue])}
                 auth:YES
                write:YES
           completion:^(id r, NSError *e) {
               if (!e)
                   [[NSNotificationCenter defaultCenter] postNotificationName:@"SteamWishlistChanged"
                                                                       object:nil];
               c(r, e);
           }];
}
+ (STNHTTPTask *)cart:(STResult)c
{
    return [self call:@"AccountCart"
               method:@"GetCart"
               fields:@{@"user_country" : STCountry()}
                 auth:YES
                write:NO
           completion:c];
}
+ (STNHTTPTask *)addPackage:(NSNumber *)packageid completion:(STResult)c
{
    return [self call:@"AccountCart"
               method:@"AddItemsToCart"
               fields:@{@"user_country" : STCountry(), @"items" : @[ @{@"packageid" : packageid} ]}
                 auth:YES
                write:YES
           completion:c];
}
+ (STNHTTPTask *)removeCartLine:(NSString *)line completion:(STResult)c
{
    return [self call:@"AccountCart"
               method:@"RemoveItemFromCart"
               fields:@{@"line_item_id" : line, @"user_country" : STCountry()}
                 auth:YES
                write:YES
           completion:c];
}
+ (STNHTTPTask *)reviews:(NSString *)appid
                 filters:(NSDictionary *)f
                  cursor:(NSString *)cursor
              completion:(STResult)c
{
    NSMutableDictionary *input = [@{
        @"appid" : @([appid integerValue]),
        @"filter" : f[@"sort"] ?: @0,
        @"languages" : @[ [f[@"allLanguages"] boolValue] ? @"all" : STLanguage() ],
        @"review_type" : f[@"type"] ?: @0,
        @"purchase_type" : @1,
        @"num_per_page" : @30,
        @"cursor" : cursor ?: @"*"
    } mutableCopy];
    return [self call:@"UserReviews" method:@"GetAppReviews" fields:input auth:NO write:NO completion:c];
}
+ (void)playerBatch:(NSArray *)ids
              index:(NSUInteger)i
              items:(NSMutableArray *)out
               task:(STNHTTPTask *)outer
         completion:(STResult)c
{
    if (outer.isCancelled)
        return;
    if (i >= ids.count)
    {
        outer.cancelBlock = nil;
        c(out, nil);
        return;
    }
    NSArray *chunk = [ids subarrayWithRange:NSMakeRange(i, MIN((NSUInteger)100, ids.count - i))];
    STNHTTPTask *inner = [self players:chunk
                            completion:^(id raw, NSError *e) {
                                if (outer.isCancelled)
                                    return;
                                if (e)
                                {
                                    outer.cancelBlock = nil;
                                    c(out, e);
                                    return;
                                }
                                [out addObjectsFromArray:STNArr(raw) ?: @[]];
                                [self playerBatch:ids
                                            index:i + chunk.count
                                            items:out
                                             task:outer
                                       completion:c];
                            }];
    outer.cancelBlock = ^{
        [inner cancel];
    };
}
+ (STNHTTPTask *)players:(NSArray *)ids completion:(STResult)c
{
    if (ids.count > 100)
    {
        STNHTTPTask *outer = [STNHTTPTask new];
        [self playerBatch:ids index:0 items:[NSMutableArray array] task:outer completion:c];
        return outer;
    }
    return [self call:@"Player"
               method:@"GetPlayerLinkDetails"
               fields:@{@"steamids" : ids}
                 auth:YES
                write:NO
           completion:^(id raw, NSError *e) {
               NSDictionary *r = STNDict(raw);
               NSMutableArray *a = [NSMutableArray array];
               for (NSDictionary *item in STNArr(r[@"accounts"]))
               {
                   NSDictionary *pub = STNDict(item[@"public_data"]), *priv = STNDict(item[@"private_data"]);
                   NSMutableDictionary *p = [pub mutableCopy] ?: [NSMutableDictionary dictionary];
                   [p addEntriesFromDictionary:priv ?: @{}];
                   p[@"name"] = pub[@"persona_name"] ?: pub[@"steamid"] ?: @"Steam";
                   [a addObject:p];
               }
               c(a, e);
           }];
}
+ (STNHTTPTask *)friends:(NSString *)steamid completion:(STResult)c
{
    NSString *sid = steamid ?: STSID();
    if ([sid isEqualToString:STSID()])
    {
        STNHTTPTask *outer = [STNHTTPTask new];
        [STAccounts token:^(id token, NSError *e) {
            if (outer.isCancelled)
                return;
            if (e)
            {
                c(nil, e);
                return;
            }
            NSString *cookie = [NSString
                stringWithFormat:@"steamLoginSecure=%@",
                                 [ALUtils urlEncode:[NSString stringWithFormat:@"%@||%@", sid, token]]];
            STNHTTPTask *request = [STNHTTP
                   getJSON:@"https://steamcommunity.com/textfilter/ajaxgetfriendslist"
                   headers:@{@"Cookie" : cookie}
                completion:^(id raw, NSInteger status, NSError *err) {
                    if (outer.isCancelled)
                        return;
                    if (![sid isEqualToString:STSID()])
                    {
                        c(nil, STServiceError(-25, STText(@"Account changed.", @"Účet se změnil.")));
                        return;
                    }
                    NSDictionary *r = STNDict(raw);
                    NSArray *friends = STNArr(STNDict(r[@"friendslist"])[@"friends"]);
                    if (err || [r[@"success"] integerValue] != 1 || !friends)
                    {
                        c(nil, err
                                   ?: STServiceError(-26, STText(@"Steam did not return your friends list.",
                                                                 @"Steam nevrátil seznam přátel.")));
                        return;
                    }
                    NSMutableArray *ids = [NSMutableArray array];
                    for (NSDictionary *friend in friends)
                        if ([friend[@"efriendrelationship"] integerValue] == 3 &&
                            STNStr(friend[@"ulfriendid"]))
                            [ids addObject:STNStr(friend[@"ulfriendid"])];
                    if (!ids.count)
                    {
                        c(@[], nil);
                        return;
                    }
                    STNHTTPTask *players = [self players:ids completion:c];
                    outer.cancelBlock = ^{
                        [players cancel];
                    };
                }];
            outer.cancelBlock = ^{
                [request cancel];
            };
        }];
        return outer;
    }
    STNHTTPTask *outer = [STNHTTPTask new];
    STNHTTPTask *t = [self
            legacy:@"ISteamUser"
            method:@"GetFriendList"
           version:1
            fields:@{@"steamid" : sid, @"relationship" : @"friend"}
              auth:YES
        completion:^(id raw, NSError *e) {
            if (outer.isCancelled)
                return;
            NSDictionary *r = STNDict(raw);
            NSArray *list = STNArr(STNDict(r[@"friendslist"])[@"friends"]) ?: STNArr(r[@"friends"]);
            if (!e && list)
            {
                NSMutableArray *ids = [NSMutableArray array];
                for (NSDictionary *f in list)
                    if (f[@"steamid"])
                        [ids addObject:f[@"steamid"]];
                if (!ids.count)
                {
                    c(@[], nil);
                    return;
                }
                STNHTTPTask *next = [self players:ids completion:c];
                outer.cancelBlock = ^{
                    [next cancel];
                };
                return;
            }
            [STAccounts token:^(id token, NSError *tokenError) {
                if (outer.isCancelled)
                    return;
                if (tokenError)
                {
                    c(nil, tokenError);
                    return;
                }
                NSString *cookie = [NSString
                    stringWithFormat:@"steamLoginSecure=%@",
                                     [ALUtils
                                         urlEncode:[NSString stringWithFormat:@"%@||%@", STSID(), token]]];
                STNHTTPTask *next = [STNHTTP
                           get:[NSString
                                   stringWithFormat:@"https://steamcommunity.com/profiles/%@/friends/?xml=1",
                                                    [ALUtils urlEncode:sid]]
                       headers:@{@"Cookie" : cookie}
                    completion:^(NSInteger status, NSData *body, NSDictionary *h, NSError *err) {
                        if (outer.isCancelled)
                            return;
                        STFriendsXML *delegate = [STFriendsXML new];
                        delegate.ids = [NSMutableArray array];
                        NSXMLParser *p = [[NSXMLParser alloc] initWithData:body ?: [NSData data]];
                        p.shouldResolveExternalEntities = NO;
                        p.delegate = delegate;
                        BOOL ok = [p parse];
                        if (err || !ok)
                        {
                            c(nil, err ?: e);
                            return;
                        }
                        if (!delegate.ids.count)
                        {
                            c(@[], nil);
                            return;
                        }
                        STNHTTPTask *players = [self players:delegate.ids completion:c];
                        outer.cancelBlock = ^{
                            [players cancel];
                        };
                    }];
                outer.cancelBlock = ^{
                    [next cancel];
                };
            }];
        }];
    outer.cancelBlock = ^{
        [t cancel];
    };
    return outer;
}
+ (STNHTTPTask *)achievements:(NSString *)appid steamid:(NSString *)steamid completion:(STResult)c
{
    STNHTTPTask *outer = [STNHTTPTask new];
    STNHTTPTask *one =
        [self call:@"Player"
                method:@"GetGameAchievements"
                fields:@{@"appid" : @([appid integerValue]), @"language" : STLanguage()}
                  auth:YES
                 write:NO
            completion:^(id raw, NSError *e) {
                if (outer.isCancelled)
                    return;
                NSDictionary *schema = STNDict(raw);
                if (e)
                {
                    c(nil, e);
                    return;
                }
                STNHTTPTask *two = [self call:@"Player"
                    method:@"GetUserAchievements"
                    fields:@{
                        @"appid" : @([appid integerValue]),
                        @"steamid" : steamid ?: STSID()
                    }
                    auth:YES
                    write:NO
                    completion:^(id value, NSError *err) {
                        if (outer.isCancelled)
                            return;
                        NSDictionary *r = STNDict(value);
                        NSMutableDictionary *status = [NSMutableDictionary dictionary];
                        for (NSDictionary *a in STNArr(r[@"achievements"]))
                            status[STNStr(a[@"internal_key"]) ?: @""] = a;
                        NSMutableArray *result = [NSMutableArray array];
                        NSUInteger unlocked = 0;
                        for (NSDictionary *a in STNArr(schema[@"achievements"]))
                        {
                            NSMutableDictionary *item = [a mutableCopy];
                            for (NSString *key in @[ @"icon", @"icon_gray" ])
                            {
                                NSString *icon = STNStr(item[key]);
                                if (icon.length && ![icon hasPrefix:@"http"])
                                    item[key] =
                                        [NSString stringWithFormat:@"https://shared.akamai.steamstatic.com/"
                                                                   @"community_assets/images/apps/%@/%@",
                                                                   appid, [ALUtils urlEncode:icon]];
                            }
                            NSDictionary *s = status[STNStr(a[@"internal_key"]) ?: @""];
                            [item addEntriesFromDictionary:s ?: @{}];
                            if ([item[@"unlocked"] boolValue])
                                unlocked++;
                            [result addObject:item];
                        }
                        c(@{@"items" : result, @"unlocked" : @(unlocked), @"total" : @(result.count)}, err);
                    }];
                outer.cancelBlock = ^{
                    [two cancel];
                };
            }];
    outer.cancelBlock = ^{
        [one cancel];
    };
    return outer;
}
+ (STNHTTPTask *)news:(NSString *)appid completion:(STResult)c
{
    return [self legacy:@"ISteamNews"
                 method:@"GetNewsForApp"
                version:2
                 fields:@{@"appid" : @([appid integerValue]), @"count" : @30, @"maxlength" : @5000}
                   auth:NO
             completion:^(id raw, NSError *e) {
                 NSDictionary *r = STNDict(raw);
                 c(STNDict(r[@"appnews"])[@"newsitems"] ?: @[], e);
             }];
}
+ (STNHTTPTask *)profile:(NSString *)identifier completion:(STResult)c
{
    NSString *v =
        [identifier stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (!v.length)
        v = STSID();
    if ([v rangeOfString:@"steamcommunity.com/"].location != NSNotFound)
    {
        NSURL *u = [NSURL URLWithString:[v hasPrefix:@"http"] ? v : [@"https://" stringByAppendingString:v]];
        NSArray *p = u.pathComponents;
        if (p.count >= 3)
            v = p[2];
    }
    BOOL numeric =
        v.length == 17 &&
        [v rangeOfCharacterFromSet:[[NSCharacterSet decimalDigitCharacterSet] invertedSet]].location ==
            NSNotFound;
    if (numeric)
        return [STAPI profile:v completion:c];
    NSString *u =
        [NSString stringWithFormat:@"https://steamcommunity.com/id/%@/?xml=1", [ALUtils urlEncode:v]];
    return [STNHTTP get:u
                headers:nil
             completion:^(NSInteger status, NSData *body, NSDictionary *h, NSError *e) {
                 NSString *html = [[NSString alloc] initWithData:body encoding:NSUTF8StringEncoding] ?: @"";
                 NSRegularExpression *re =
                     [NSRegularExpression regularExpressionWithPattern:@"<steamID64>([0-9]{17})</steamID64>"
                                                               options:0
                                                                 error:NULL];
                 NSTextCheckingResult *m = [re firstMatchInString:html
                                                          options:0
                                                            range:NSMakeRange(0, html.length)];
                 if (!m || e)
                 {
                     c(nil, e
                                ?: STServiceError(-26, STText(@"Player not found. Enter a SteamID, profile "
                                                              @"link or exact custom profile name.",
                                                              @"Hráč nebyl nalezen. Zadej SteamID, odkaz "
                                                              @"nebo přesný vlastní název profilu.")));
                     return;
                 }
                 [STAPI profile:[html substringWithRange:[m rangeAtIndex:1]] completion:c];
             }];
}
+ (STNHTTPTask *)activity:(STResult)c
{
    STNHTTPTask *outer = [STNHTTPTask new];
    [STAccounts token:^(id token, NSError *e) {
        if (outer.isCancelled)
            return;
        if (e)
        {
            c(nil, e);
            return;
        }
        NSString *cookie = [NSString
            stringWithFormat:@"steamLoginSecure=%@",
                             [ALUtils urlEncode:[NSString stringWithFormat:@"%@||%@", STSID(), token]]];
        STNHTTPTask *inner = [STNHTTP
                   get:@"https://steamcommunity.com/my/home/"
               headers:@{@"Cookie" : cookie}
            completion:^(NSInteger s, NSData *body, NSDictionary *h, NSError *err) {
                if (outer.isCancelled)
                    return;
                NSString *html = [[NSString alloc] initWithData:body encoding:NSUTF8StringEncoding] ?: @"";
                NSRegularExpression *re = [NSRegularExpression
                    regularExpressionWithPattern:@"(?s)<div[^>]+class=\"[^\"]*blotter_block[^\"]*\""
                                         options:0
                                           error:NULL];
                NSArray *matches = [re matchesInString:html options:0 range:NSMakeRange(0, html.length)];
                NSMutableArray *a = [NSMutableArray array];
                for (NSUInteger i = 0; i < matches.count && i < 30; i++)
                {
                    NSTextCheckingResult *match = matches[i];
                    NSUInteger begin = match.range.location,
                               end = i + 1 < matches.count
                                         ? [(NSTextCheckingResult *)matches[i + 1] range].location
                                         : MIN(html.length, begin + 15000);
                    NSString *text = STPlain([html substringWithRange:NSMakeRange(begin, end - begin)]);
                    text = [text
                        stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
                    if (text.length)
                        [a addObject:@{
                            @"title" : STText(@"Friends activity", @"Aktivita přátel"),
                            @"text" : [ALUtils truncate:text to:2500]
                        }];
                }
                c(a, err
                         ?: (([html rangeOfString:@"login_btn"].location != NSNotFound && !matches.count)
                                 ? STServiceError(-21, STText(@"Steam could not open your activity session.",
                                                              @"Steam nemohl otevřít relaci pro aktivitu."))
                                 : nil));
            }];
        outer.cancelBlock = ^{
            [inner cancel];
        };
    }];
    return outer;
}
+ (STNHTTPTask *)messages:(NSString *)friendID completion:(STResult)c
{
    return [self call:@"FriendMessages"
               method:@"GetRecentMessages"
               fields:@{
                   @"steamid1" : STSID(),
                   @"steamid2" : friendID,
                   @"count" : @50,
                   @"most_recent_conversation" : @YES,
                   @"bbcode_format" : @NO
               }
                 auth:YES
                write:NO
           completion:c];
}
+ (STNHTTPTask *)send:(NSString *)text to:(NSString *)friendID completion:(STResult)c
{
    return [self call:@"FriendMessages"
               method:@"SendMessage"
               fields:@{
                   @"steamid" : friendID,
                   @"chat_entry_type" : @1,
                   @"message" : text,
                   @"echo_to_sender" : @YES,
                   @"client_message_id" :
                       [NSString stringWithFormat:@"%llu", ((uint64_t)arc4random() << 32) | arc4random()]
               }
                 auth:YES
                write:YES
           completion:c];
}
+ (STNHTTPTask *)groupMessages:(NSString *)g room:(NSString *)r completion:(STResult)c
{
    return [self call:@"ChatRoom"
               method:@"GetMessageHistory"
               fields:@{@"chat_group_id" : g, @"chat_id" : r, @"max_count" : @50}
                 auth:YES
                write:NO
           completion:c];
}
+ (STNHTTPTask *)send:(NSString *)text group:(NSString *)g room:(NSString *)r completion:(STResult)c
{
    return [self call:@"ChatRoom"
               method:@"SendChatMessage"
               fields:@{@"chat_group_id" : g, @"chat_id" : r, @"message" : text, @"echo_to_sender" : @YES}
                 auth:YES
                write:YES
           completion:c];
}
+ (STNHTTPTask *)comments:(NSString *)sid completion:(STResult)c
{
    return [self call:@"Community"
               method:@"GetCommentThread"
               fields:@{
                   @"steamid" : sid,
                   @"comment_thread_type" : @10,
                   @"gidfeature" : @"18446744073709551615",
                   @"count" : @30,
                   @"oldest_first" : @NO
               }
                 auth:YES
                write:NO
           completion:c];
}
+ (STNHTTPTask *)postComment:(NSString *)text steamid:(NSString *)sid completion:(STResult)c
{
    return [self call:@"Community"
               method:@"PostCommentToThread"
               fields:@{
                   @"steamid" : sid,
                   @"comment_thread_type" : @10,
                   @"gidfeature" : @"18446744073709551615",
                   @"text" : text
               }
                 auth:YES
                write:YES
           completion:c];
}
+ (void)checkSales
{
    if (![STAccounts active] || ![[NSUserDefaults standardUserDefaults] boolForKey:@"SteamSaleAlerts"])
        return;
    double last = [[STData value:@"lastSaleCheck" fallback:@0] doubleValue];
    if ([[NSDate date] timeIntervalSince1970] - last < 1800)
        return;
    [STData setValue:@([[NSDate date] timeIntervalSince1970]) key:@"lastSaleCheck"];
    NSString *sid = STSID();
    [self call:@"Wishlist"
            method:@"GetWishlistItemsOnSale"
            fields:@{@"context" : STContext(), @"data_request" : STRequestData()}
              auth:YES
             write:NO
        completion:^(id raw, NSError *e) {
            if (e || ![sid isEqualToString:STSID()])
                return;
            NSDictionary *r = STNDict(raw);
            NSDictionary *old = STNDict([STData value:@"salePrices" fallback:nil]);
            BOOL initial = old == nil;
            NSMutableDictionary *prices = [NSMutableDictionary dictionary];
            for (NSDictionary *item in STNArr(r[@"items"]))
            {
                NSDictionary *g = STNormalizeItem(item[@"store_item"] ?: item);
                NSString *key = STID(g), *price = STMoney(g);
                prices[key] = price;
                if (!initial && (!old[key] || ![old[key] isEqual:price]))
                {
                    UILocalNotification *n = [UILocalNotification new];
                    n.alertBody = [NSString
                        stringWithFormat:STText(@"Wishlist sale: %@ — %@", @"Sleva v seznamu přání: %@ — %@"),
                                         g[@"name"], price];
                    n.soundName = UILocalNotificationDefaultSoundName;
                    [[UIApplication sharedApplication] presentLocalNotificationNow:n];
                }
            }
            [STData setValue:prices key:@"salePrices"];
        }];
}
@end
