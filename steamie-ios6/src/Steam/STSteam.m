#import "STSteam.h"
#import <Security/Security.h>
NSString *STText(NSString *en, NSString *cs)
{
    NSString *lang =
        [[NSLocale preferredLanguages] count] ? [[NSLocale preferredLanguages] objectAtIndex:0] : @"en";
    return [lang hasPrefix:@"cs"] ? cs : en;
}
NSString *STLanguage(void)
{
    return [STText(@"en", @"cs") isEqualToString:@"cs"] ? @"czech" : @"english";
}
NSString *STCountry(void)
{
    NSString *cc = [[NSUserDefaults standardUserDefaults] stringForKey:@"SteamCountry"]
                       ?: [[NSLocale currentLocale] objectForKey:NSLocaleCountryCode];
    return cc.length == 2 ? [cc uppercaseString] : @"US";
}
NSString *STPlain(NSString *html)
{
    if (![html isKindOfClass:[NSString class]])
        return @"";
    NSString *s = [html stringByReplacingOccurrencesOfString:@"(?is)<(script|style)[^>]*>.*?</\\1>"
                                                  withString:@""
                                                     options:NSRegularExpressionSearch
                                                       range:NSMakeRange(0, html.length)];
    s = [s stringByReplacingOccurrencesOfString:@"(?i)<br\\s*/?>|</p>|</div>|</li>|</h[1-6]>"
                                     withString:@"\n"
                                        options:NSRegularExpressionSearch
                                          range:NSMakeRange(0, s.length)];
    s = [s stringByReplacingOccurrencesOfString:@"<[^>]*>"
                                     withString:@""
                                        options:NSRegularExpressionSearch
                                          range:NSMakeRange(0, s.length)];
    NSDictionary *entities = @{
        @"&amp;" : @"&",
        @"&quot;" : @"\"",
        @"&#39;" : @"'",
        @"&apos;" : @"'",
        @"&lt;" : @"<",
        @"&gt;" : @">",
        @"&nbsp;" : @" "
    };
    for (NSString *key in entities)
        s = [s stringByReplacingOccurrencesOfString:key withString:entities[key]];
    s = [s stringByReplacingOccurrencesOfString:@"\\[/?(?:b|i|u|h[1-6]|list|olist|strike)\\]"
                                     withString:@""
                                        options:NSRegularExpressionSearch
                                          range:NSMakeRange(0, s.length)];
    return [s stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
}
static NSString *STEncode(NSString *s)
{
    return [ALUtils urlEncode:s ?: @""];
}
static NSError *STError(NSString *message)
{
    return ALMakeError(-20, message);
}
static NSDictionary *STJWT(NSString *jwt)
{
    NSArray *parts = [jwt componentsSeparatedByString:@"."];
    if (parts.count != 3)
        return nil;
    NSString *b = [parts[1] stringByReplacingOccurrencesOfString:@"-" withString:@"+"];
    b = [b stringByReplacingOccurrencesOfString:@"_" withString:@"/"];
    while (b.length % 4)
        b = [b stringByAppendingString:@"="];
    return STNDict([ALUtils JSONObjectFromData:[ALUtils base64Decode:b]]);
}
static NSMutableDictionary *STKeyQuery(NSString *sid)
{
    return [@{
        (__bridge id)kSecClass : (__bridge id)kSecClassGenericPassword,
        (__bridge id)kSecAttrService : @"com.ios6.steamie.tokens",
        (__bridge id)kSecAttrAccount : sid
    } mutableCopy];
}
static NSDictionary *STTokens(NSString *sid)
{
    if (!sid.length)
        return nil;
    NSMutableDictionary *q = STKeyQuery(sid);
    q[(__bridge id)kSecReturnData] = @YES;
    CFTypeRef out = NULL;
    OSStatus rc = SecItemCopyMatching((__bridge CFDictionaryRef)q, &out);
    NSData *d = rc == errSecSuccess ? CFBridgingRelease(out) : nil;
    return STNDict([ALUtils JSONObjectFromData:d]);
}
static BOOL STSaveTokens(NSString *sid, NSDictionary *tokens)
{
    NSMutableDictionary *q = STKeyQuery(sid);
    NSData *d = [ALUtils JSONDataFromObject:tokens];
    if (!d)
        return NO;
    NSDictionary *attrs = @{(__bridge id)kSecValueData : d};
    OSStatus rc = SecItemUpdate((__bridge CFDictionaryRef)q, (__bridge CFDictionaryRef)attrs);
    if (rc == errSecItemNotFound)
    {
        [q addEntriesFromDictionary:attrs];
        q[(__bridge id)kSecAttrAccessible] = (__bridge id)kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly;
        rc = SecItemAdd((__bridge CFDictionaryRef)q, NULL);
    }
    return rc == errSecSuccess;
}
@implementation STAccounts
+ (NSArray *)all
{
    id a = [[NSUserDefaults standardUserDefaults] arrayForKey:@"SteamAccounts"];
    return STNArr(a) ?: @[];
}
+ (NSDictionary *)active
{
    NSString *sid = [[NSUserDefaults standardUserDefaults] stringForKey:@"SteamActiveAccount"];
    for (NSDictionary *a in [self all])
        if ([a[@"steamid"] isEqualToString:sid])
            return a;
    return nil;
}
+ (void)select:(NSString *)sid
{
    NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
    [d setObject:sid ?: @"" forKey:@"SteamActiveAccount"];
    [d synchronize];
    [[NSNotificationCenter defaultCenter] postNotificationName:@"SteamAccountChanged" object:nil];
}
+ (BOOL)saveLogin:(NSDictionary *)r error:(NSError **)error
{
    NSString *access = STNStr(r[@"access_token"]), *refresh = STNStr(r[@"refresh_token"]);
    NSDictionary *jwt = STJWT(access);
    NSString *sid = STNStr(jwt[@"sub"]);
    if (!sid.length || !refresh.length || [jwt[@"exp"] doubleValue] < [[NSDate date] timeIntervalSince1970])
    {
        if (error)
            *error = STError(STText(@"Steam returned an incomplete login. Please try again.",
                                    @"Steam vrátil neúplné přihlášení. Zkus to znovu."));
        return NO;
    }
    if (!STSaveTokens(sid, @{@"access" : access, @"refresh" : refresh}))
    {
        if (error)
            *error = STError(STText(@"Could not save this login in the keychain.",
                                    @"Přihlášení se nepodařilo bezpečně uložit."));
        return NO;
    }
    NSMutableArray *a = [[self all] mutableCopy];
    for (NSInteger i = (NSInteger)a.count - 1; i >= 0; i--)
        if ([STNDict(a[(NSUInteger)i])[@"steamid"] isEqualToString:sid])
            [a removeObjectAtIndex:(NSUInteger)i];
    [a addObject:@{@"steamid" : sid, @"name" : STNStr(r[@"account_name"]) ?: sid}];
    [[NSUserDefaults standardUserDefaults] setObject:a forKey:@"SteamAccounts"];
    [self select:sid];
    return YES;
}
+ (void)remove:(NSString *)sid
{
    SecItemDelete((__bridge CFDictionaryRef)STKeyQuery(sid));
    NSMutableArray *a = [[self all] mutableCopy];
    for (NSInteger i = (NSInteger)a.count - 1; i >= 0; i--)
        if ([STNDict(a[(NSUInteger)i])[@"steamid"] isEqualToString:sid])
            [a removeObjectAtIndex:(NSUInteger)i];
    [[NSUserDefaults standardUserDefaults] setObject:a forKey:@"SteamAccounts"];
    if ([[self active][@"steamid"] isEqualToString:sid] || ![self active])
        [self select:a.count ? STNDict(a[0])[@"steamid"] : @""];
}
+ (void)token:(STResult)completion
{
    NSDictionary *account = [self active];
    NSString *sid = account[@"steamid"];
    NSDictionary *t = STTokens(sid);
    NSString *access = t[@"access"];
    if (!t)
    {
        completion(nil, STError(STText(@"Sign in to load your Steam library.",
                                       @"Pro načtení knihovny se přihlas ke Steamu.")));
        return;
    }
    if ([STJWT(access)[@"exp"] doubleValue] > [[NSDate date] timeIntervalSince1970] + 120)
    {
        completion(access, nil);
        return;
    }
    [STAPI auth:@"GenerateAccessTokenForApp"
            fields:@{@"refresh_token" : t[@"refresh"], @"steamid" : sid, @"renewal_type" : @1}
        completion:^(id raw, NSError *e) {
            NSDictionary *value = STNDict(raw);
            NSString *fresh = STNStr(value[@"access_token"]);
            if (!fresh.length || e)
            {
                completion(nil, e
                                    ?: STError(STText(@"Your login expired. Add this account again.",
                                                      @"Přihlášení vypršelo. Přidej účet znovu.")));
                return;
            }
            NSMutableDictionary *next = [t mutableCopy];
            next[@"access"] = fresh;
            if ([value[@"refresh_token"] length])
                next[@"refresh"] = value[@"refresh_token"];
            // A completed request must not restore credentials after the account was removed or switched.
            if (![[self active][@"steamid"] isEqualToString:sid])
            {
                completion(nil, STError(STText(@"Account changed. Refresh the page.",
                                               @"Účet se změnil. Obnov stránku.")));
                return;
            }
            if (!STSaveTokens(sid, next))
            {
                completion(nil, STError(STText(@"Could not save the renewed login.",
                                               @"Obnovené přihlášení se nepodařilo uložit.")));
                return;
            }
            if (![[self active][@"steamid"] isEqualToString:sid])
            {
                completion(nil, STError(STText(@"Account changed. Refresh the page.",
                                               @"Účet se změnil. Obnov stránku.")));
                return;
            }
            completion(fresh, nil);
        }];
}
@end
@interface STProfileParser : NSObject <NSXMLParserDelegate>
@property(nonatomic, strong) NSMutableDictionary *values;
@property(nonatomic, strong) NSMutableString *text;
@property(nonatomic, copy) NSString *field;
@end
@implementation STProfileParser
- (void)parser:(NSXMLParser *)p
    didStartElement:(NSString *)e
       namespaceURI:(NSString *)n
      qualifiedName:(NSString *)q
         attributes:(NSDictionary *)a
{
    self.field = e;
    self.text = [NSMutableString string];
}
- (void)parser:(NSXMLParser *)p foundCharacters:(NSString *)s
{
    [self.text appendString:s];
}
- (void)parser:(NSXMLParser *)p foundCDATA:(NSData *)d
{
    [self.text appendString:[[NSString alloc] initWithData:d encoding:NSUTF8StringEncoding] ?: @""];
}
- (void)parser:(NSXMLParser *)p
    didEndElement:(NSString *)e
     namespaceURI:(NSString *)n
    qualifiedName:(NSString *)q
{
    if ([self.field isEqualToString:e] && self.text.length)
        self.values[e] =
            [self.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    self.field = nil;
}
@end
@implementation STAPI
+ (STNHTTPTask *)store:(NSString *)query completion:(STResult)c
{
    NSString *base = @"https://store.steampowered.com/api/";
    NSString *u = query.length ? [NSString stringWithFormat:@"%@storesearch/?term=%@&l=%@&cc=%@", base,
                                                            STEncode(query), STLanguage(), STCountry()]
                               : [NSString stringWithFormat:@"%@featuredcategories/?l=%@&cc=%@", base,
                                                            STLanguage(), STCountry()];
    return [STNHTTP getJSON:u
                    headers:nil
                 completion:^(id raw, NSInteger s, NSError *e) {
                     NSDictionary *j = STNDict(raw);
                     if (e)
                     {
                         c(nil, e);
                         return;
                     }
                     if (query.length)
                     {
                         NSArray *a = STNArr(j[@"items"]);
                         c(a, a ? nil
                                : STError(STText(@"Steam did not return search results.",
                                                 @"Steam nevrátil výsledky hledání.")));
                         return;
                     }
                     NSMutableArray *a = [NSMutableArray array];
                     NSMutableSet *seen = [NSMutableSet set];
                     for (NSString *key in @[ @"specials", @"top_sellers", @"new_releases", @"coming_soon" ])
                     {
                         for (NSDictionary *game in STNArr(STNDict(j[key])[@"items"]))
                         {
                             NSString *gid = STNStr(game[@"id"]);
                             if ([game[@"type"] integerValue] != 0)
                                 continue;
                             if (gid.length && ![seen containsObject:gid])
                             {
                                 NSMutableDictionary *g = [game mutableCopy];
                                 g[@"section"] = key;
                                 [a addObject:g];
                                 [seen addObject:gid];
                             }
                         }
                     }
                     c(a, nil);
                 }];
}
+ (STNHTTPTask *)details:(NSString *)appid completion:(STResult)c
{
    NSString *u =
        [NSString stringWithFormat:@"https://store.steampowered.com/api/appdetails/?appids=%@&l=%@&cc=%@",
                                   STEncode(appid), STLanguage(), STCountry()];
    return [STNHTTP getJSON:u
                    headers:nil
                 completion:^(id raw, NSInteger s, NSError *e) {
                     NSDictionary *j = STNDict(raw);
                     NSDictionary *entry = STNDict(j[appid]);
                     c([entry[@"success"] boolValue] ? STNDict(entry[@"data"]) : nil,
                       e
                           ?: (![entry[@"success"] boolValue]
                                   ? STError(STText(@"This game is unavailable in the selected country.",
                                                    @"Tato hra není ve vybrané zemi dostupná."))
                                   : nil));
                 }];
}
// Valve replaced /appreviews with IUserReviewsService; no developer API key is needed.
+ (STNHTTPTask *)reviews:(NSString *)appid completion:(STResult)c
{
    NSDictionary *input = @{
        @"appid" : @([appid integerValue]),
        @"filter" : @1,
        @"languages" : @[ STLanguage() ],
        @"num_per_page" : @20,
        @"purchase_type" : @1
    };
    NSString *q = [[NSString alloc] initWithData:[ALUtils JSONDataFromObject:input]
                                        encoding:NSUTF8StringEncoding];
    NSString *url = [@"https://api.steampowered.com/IUserReviewsService/GetAppReviews/v1/?input_json="
        stringByAppendingString:STEncode(q)];
    return
        [STNHTTP getJSON:url
                 headers:nil
              completion:^(id raw, NSInteger status, NSError *e) {
                  NSDictionary *j = STNDict(raw);
                  NSDictionary *r = STNDict(j[@"response"]);
                  c(r, e
                           ?: (!STNArr(r[@"reviews"])
                                   ? STError(STText(@"Reviews are unavailable.", @"Recenze nejsou dostupné."))
                                   : nil));
              }];
}
+ (STNHTTPTask *)auth:(NSString *)method fields:(NSDictionary *)fields completion:(STResult)c
{
    NSData *json = [ALUtils JSONDataFromObject:fields];
    NSString *input = [[NSString alloc] initWithData:json encoding:NSUTF8StringEncoding];
    NSData *body = [[NSString stringWithFormat:@"input_json=%@", STEncode(input)]
        dataUsingEncoding:NSUTF8StringEncoding];
    NSString *url =
        [NSString stringWithFormat:@"https://api.steampowered.com/IAuthenticationService/%@/v1/", method];
    return [STNHTTP
           request:@"POST"
               url:url
           headers:@{
               @"Content-Type" : @"application/x-www-form-urlencoded",
               @"Origin" : @"https://steamcommunity.com",
               @"User-Agent" : @"Steamie/0.1 (iOS)"
           }
              body:body
           retries:0
        completion:^(NSInteger status, NSData *data, NSDictionary *headers, NSError *e) {
            NSDictionary *j = STNDict([ALUtils JSONObjectFromData:data]);
            NSInteger result = [headers[@"x-eresult"] integerValue];
            if (!e && (status >= 400 || (result && result != 1)))
                e = STError([NSString
                    stringWithFormat:STText(@"Steam could not complete sign-in (%ld). Try again.",
                                            @"Steam nemohl dokončit přihlášení (%ld). Zkus to znovu."),
                                     (long)(result ?: status)]);
            NSDictionary *r = STNDict(j[@"response"]);
            c(r, e ?: (!r ? STError(STText(@"Invalid Steam response.", @"Neplatná odpověď Steamu.")) : nil));
        }];
}
+ (STNHTTPTask *)library:(STResult)c
{
    STNHTTPTask *outer = [STNHTTPTask new];
    NSString *sid = [STAccounts active][@"steamid"];
    [STAccounts token:^(id token, NSError *e) {
        if (outer.isCancelled)
            return;
        if (e)
        {
            c(nil, e);
            return;
        }
        NSString *u = [NSString
            stringWithFormat:
                @"https://api.steampowered.com/IPlayerService/GetOwnedGames/v1/"
                @"?access_token=%@&steamid=%@&include_appinfo=1&include_played_free_games=1&language=%@",
                STEncode(token), STEncode(sid), STLanguage()];
        STNHTTPTask *inner = [STNHTTP
               getJSON:u
               headers:nil
            completion:^(id raw, NSInteger s, NSError *err) {
                NSDictionary *j = STNDict(raw);
                outer.cancelBlock = nil;
                if (outer.isCancelled)
                    return;
                if (![[STAccounts active][@"steamid"] isEqualToString:sid])
                    return;
                NSArray *a = STNArr(STNDict(j[@"response"])[@"games"]);
                if (!a && !err && STNDict(j[@"response"])[@"game_count"])
                    a = @[];
                c(a, err
                         ?: (!a ? STError(STText(
                                      @"Steam did not return this library. Check your login and game privacy "
                                      @"settings.",
                                      @"Steam nevrátil knihovnu. Zkontroluj přihlášení a soukromí her."))
                                : nil));
            }];
        outer.cancelBlock = ^{
            [inner cancel];
        };
    }];
    return outer;
}
+ (STNHTTPTask *)profile:(NSString *)sid completion:(STResult)c
{
    return [STNHTTP
               get:[NSString stringWithFormat:@"https://steamcommunity.com/profiles/%@/?xml=1", STEncode(sid)]
           headers:nil
        completion:^(NSInteger status, NSData *data, NSDictionary *headers, NSError *e) {
            STProfileParser *delegate = [STProfileParser new];
            delegate.values = [NSMutableDictionary dictionary];
            NSXMLParser *parser = [[NSXMLParser alloc] initWithData:data ?: [NSData data]];
            parser.shouldResolveExternalEntities = NO;
            parser.delegate = delegate;
            BOOL ok = [parser parse];
            c(delegate.values, e
                                   ?: (status != 200 || !ok || !delegate.values[@"steamID64"]
                                           ? STError(STText(@"This profile is unavailable or private.",
                                                            @"Profil není dostupný nebo je soukromý."))
                                           : nil));
        }];
}
@end
