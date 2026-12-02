#import "VBAPI.h"
#import "CVCommon.h"
#import "CVUtils.h"
#include "mbedtls/gcm.h"
#include <CommonCrypto/CommonDigest.h>
#include <libxml/HTMLparser.h>
#include <libxml/xpath.h>

NSString *VBText(NSString *cs, NSString *en) {
  NSString *choice =
      [[NSUserDefaults standardUserDefaults] stringForKey:@"VBLanguage"];
  NSString *lang =
      choice.length ? choice : [[NSLocale preferredLanguages] objectAtIndex:0];
  return [lang hasPrefix:@"cs"] ? cs : en;
}
NSString *VBAbsolute(NSString *path) {
  return path.length
             ? [[NSURL
                   URLWithString:path
                   relativeToURL:[NSURL URLWithString:@"https://vidbox.cx/"]]
                   absoluteString]
             : @"";
}
static NSString *VBString(xmlChar *s) {
  if (!s)
    return @"";
  NSString *t = [NSString stringWithUTF8String:(const char *)s] ?: @"";
  xmlFree(s);
  return
      [t stringByTrimmingCharactersInSet:[NSCharacterSet
                                             whitespaceAndNewlineCharacterSet]];
}
static NSString *VBAttr(xmlNodePtr n, NSString *a) {
  return n ? VBString(xmlGetProp(n, (const xmlChar *)a.UTF8String)) : @"";
}
static NSArray *VBNodes(xmlDocPtr d, xmlNodePtr node, NSString *path) {
  xmlXPathContextPtr c = xmlXPathNewContext(d);
  c->node = node;
  xmlXPathObjectPtr o =
      xmlXPathEvalExpression((const xmlChar *)path.UTF8String, c);
  NSMutableArray *a = [NSMutableArray array];
  if (o && o->nodesetval)
    for (int i = 0; i < o->nodesetval->nodeNr; i++)
      [a addObject:[NSValue valueWithPointer:o->nodesetval->nodeTab[i]]];
  if (o)
    xmlXPathFreeObject(o);
  xmlXPathFreeContext(c);
  return a;
}
static xmlNodePtr VBNode(xmlDocPtr d, xmlNodePtr n, NSString *p) {
  return [CVFirst(VBNodes(d, n, p)) pointerValue];
}
static NSString *VBContent(xmlDocPtr d, xmlNodePtr n, NSString *p) {
  xmlNodePtr node = VBNode(d, n, p);
  return node ? VBString(xmlNodeGetContent(node)) : @"";
}
static NSString *VBMatch(NSString *text, NSString *pattern) {
  NSTextCheckingResult *r = [[NSRegularExpression
      regularExpressionWithPattern:pattern
                           options:NSRegularExpressionDotMatchesLineSeparators
                             error:NULL]
      firstMatchInString:text
                 options:0
                   range:NSMakeRange(0, text.length)];
  return r && r.numberOfRanges > 1
             ? [text substringWithRange:[r rangeAtIndex:1]]
             : nil;
}
static NSDictionary *VBHeaders(NSString *referer) {
  return @{
    @"User-Agent" : @"Mozilla/5.0",
    @"Referer" : referer ?: @"https://vidbox.cx/",
    @"X-Requested-With" : @"XMLHttpRequest"
  };
}
static NSError *VBError(NSString *cs, NSString *en) {
  return CVMakeError(CVErrorAPI, VBText(cs, en));
}

@implementation VBAPI
+ (CVHTTPTask *)catalog:(NSString *)url
             completion:(void (^)(NSArray *, NSString *, NSError *))done {
  return [CVHTTP
             get:VBAbsolute(url)
         headers:VBHeaders(nil)
      completion:^(NSInteger status, NSData *body, NSDictionary *headers,
                   NSError *error) {
        if (error || status != 200) {
          done(
              nil, nil,
              error
                  ?: VBError(@"Katalog se nepodařilo načíst. Zkuste to znovu.",
                             @"Could not load the catalog. Please try again."));
          return;
        }
        dispatch_async(dispatch_get_global_queue(0, 0), ^{
          xmlDocPtr d =
              htmlReadMemory(body.bytes, (int)body.length, NULL, "UTF-8",
                             HTML_PARSE_RECOVER | HTML_PARSE_NOERROR |
                                 HTML_PARSE_NOWARNING | HTML_PARSE_NONET);
          NSMutableArray *items = [NSMutableArray array];
          NSMutableSet *seen = [NSMutableSet set];
          if (d)
            for (NSValue *v in VBNodes(
                     d, NULL, @"//article[contains(@class,'vb-tile')]")) {
              xmlNodePtr n = v.pointerValue,
                         a = VBNode(d, n,
                                    @".//a[contains(@class,'vb-tile__link')]"),
                         img = VBNode(d, n, @".//img");
              NSString *link = VBAbsolute(VBAttr(a, @"href")),
                       *title = VBAttr(a, @"title");
              if (!title.length)
                title = VBContent(d, n, @".//h3");
              if (!title.length || !link.length || [seen containsObject:link])
                continue;
              [seen addObject:link];
              [items addObject:@{
                @"url" : link,
                @"title" : title,
                @"poster" : VBAbsolute(VBAttr(img, @"src")),
                @"year" : VBContent(d, n, @".//time"),
                @"rating" :
                    VBContent(d, n, @".//*[contains(@class,'chip--rate')]"),
                @"type" : ([link rangeOfString:@"/show/"].location != NSNotFound
                               ? @"series"
                               : @"movie")
              }];
            }
          NSString *next = nil;
          if (d) {
            // The active page is followed by a numeric page link; the final
            // arrow can be the last page.
            xmlNodePtr active = VBNode(
                d, NULL, @"//a[contains(@class,'pagination__link--active')]");
            NSInteger page =
                active ? [VBString(xmlNodeGetContent(active)) integerValue] : 1;
            for (NSValue *v in VBNodes(
                     d, NULL, @"//a[contains(@class,'pagination__link')]")) {
              xmlNodePtr n = v.pointerValue;
              if ([VBString(xmlNodeGetContent(n)) integerValue] == page + 1) {
                next = VBAbsolute(VBAttr(n, @"href"));
                break;
              }
            }
            xmlFreeDoc(d);
          }
          CVMain(^{
            done(items, next, nil);
          });
        });
      }];
}
+ (CVHTTPTask *)detail:(NSDictionary *)item
            completion:(void (^)(NSDictionary *, NSError *))done {
  return [CVHTTP
             get:item[@"url"]
         headers:VBHeaders(nil)
      completion:^(NSInteger status, NSData *body, NSDictionary *headers,
                   NSError *error) {
        if (error || status != 200) {
          done(nil, error
                        ?: VBError(@"Detail není dostupný.",
                                   @"Title details are unavailable."));
          return;
        }
        dispatch_async(dispatch_get_global_queue(0, 0), ^{
          xmlDocPtr d =
              htmlReadMemory(body.bytes, (int)body.length, NULL, "UTF-8",
                             HTML_PARSE_RECOVER | HTML_PARSE_NOERROR |
                                 HTML_PARSE_NOWARNING | HTML_PARSE_NONET);
          if (!d) {
            CVMain(^{
              done(nil, VBError(@"Neplatná odpověď webu.",
                                @"Invalid website response."));
            });
            return;
          }
          NSMutableDictionary *result = [item mutableCopy];
          NSString *title =
              VBContent(d, NULL, @"//h1[contains(@class,'vb-mv__title')]");
          if (title.length)
            result[@"title"] = title;
          result[@"description"] =
              VBContent(d, NULL, @"//p[contains(@class,'vb-mv__desc')]");
          result[@"meta"] =
              VBContent(d, NULL, @"//div[contains(@class,'vb-mv__meta')]");
          NSMutableArray *providers = [NSMutableArray array],
                         *episodes = [NSMutableArray array],
                         *genres = [NSMutableArray array];
          for (NSValue *v in VBNodes(
                   d, NULL,
                   @"//button[contains(@class,'vb-srv') and @data-url]")) {
            xmlNodePtr n = v.pointerValue;
            [providers addObject:@{
              @"name" : VBAttr(n, @"data-name"),
              @"url" : VBAttr(n, @"data-url")
            }];
          }
          for (NSValue *v in VBNodes(d, NULL, @"//button[@data-episode-url]")) {
            xmlNodePtr n = v.pointerValue;
            [episodes addObject:@{
              @"url" : VBAbsolute(VBAttr(n, @"data-episode-url")),
              @"title" : VBAttr(n, @"title"),
              @"season" : VBAttr(n, @"data-season"),
              @"episode" : VBAttr(n, @"data-episode")
            }];
          }
          for (NSValue *v in VBNodes(d, NULL,
                                     @"//a[contains(@class,'vb-mv__genre')]")) {
            xmlNodePtr n = v.pointerValue;
            [genres addObject:@{
              @"title" : VBString(xmlNodeGetContent(n)),
              @"url" : VBAbsolute(VBAttr(n, @"href"))
            }];
          }
          result[@"providers"] = providers;
          result[@"episodes"] = episodes;
          result[@"genres"] = genres;
          xmlFreeDoc(d);
          CVMain(^{
            done(result, nil);
          });
        });
      }];
}
+ (CVHTTPTask *)episode:(NSDictionary *)ep
             completion:(void (^)(NSArray *, NSError *))done {
  return [CVHTTP
         getJSON:ep[@"url"]
         headers:VBHeaders(nil)
      completion:^(id json, NSInteger status, NSError *error) {
        NSMutableArray *out = [NSMutableArray array];
        for (NSDictionary *entry in CVArr(CVDict(json)[@"playerSources"])) {
          NSString *url =
              [CVStr(entry[@"url"]) stringByReplacingOccurrencesOfString:@"\\/"
                                                              withString:@"/"];
          if (url.length)
            [out addObject:@{
              @"name" : CVStr(entry[@"name"]) ?: @"Video",
              @"url" : url
            }];
        }
        done(out,
             error
                 ?: (!out.count
                         ? VBError(@"Tato epizoda zatím nemá zdroj videa.",
                                   @"This episode has no video source yet.")
                         : nil));
      }];
}
// This is the same public response envelope consumed by the provider's own
// browser player. Only a fresh server-issued data URL is used; no token is
// forged, persisted or logged.
+ (NSData *)decode:(NSString *)text url:(NSURL *)url {
  NSString *token = [CVUtils parseQuery:url.query][@"token"];
  if (![url.path hasPrefix:@"/data/"] || !token.length)
    return nil;
  NSString *context = [NSString
      stringWithFormat:
          @"spv3-data-response|spv3-build-1787821613-50e5fc97c9dce367|%@|%@",
          url.path, token];
  NSData *input = [context dataUsingEncoding:NSUTF8StringEncoding];
  unsigned char key[CC_SHA256_DIGEST_LENGTH];
  CC_SHA256(input.bytes, (CC_LONG)input.length, key);
  NSString *base = [[[text
      stringByTrimmingCharactersInSet:[NSCharacterSet
                                          whitespaceAndNewlineCharacterSet]]
      stringByReplacingOccurrencesOfString:@"-"
                                withString:@"+"]
      stringByReplacingOccurrencesOfString:@"_"
                                withString:@"/"];
  // NSData's base64 initializer is iOS 7+. The small decoder here is portable
  // to iOS 6.
  const char *chars = base.UTF8String;
  NSMutableData *decoded = [NSMutableData data];
  unsigned int acc = 0, bits = 0;
  for (NSUInteger i = 0; i < strlen(chars); i++) {
    char ch = chars[i];
    const char *alphabet =
        "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
    const char *v = strchr(alphabet, ch);
    if (!v)
      continue;
    acc = (acc << 6) | (unsigned int)(v - alphabet);
    bits += 6;
    if (bits >= 8) {
      bits -= 8;
      unsigned char byte = (acc >> bits) & 255;
      [decoded appendBytes:&byte length:1];
    }
  }
  if (decoded.length < 28 || decoded.length > 2 * 1024 * 1024)
    return nil;
  NSMutableData *plain = [NSMutableData dataWithLength:decoded.length - 28];
  const unsigned char *raw = decoded.bytes;
  mbedtls_gcm_context g;
  mbedtls_gcm_init(&g);
  int rc = mbedtls_gcm_setkey(&g, MBEDTLS_CIPHER_ID_AES, key, 256);
  if (!rc)
    rc = mbedtls_gcm_auth_decrypt(&g, plain.length, raw, 12, NULL, 0,
                                  raw + decoded.length - 16, 16, raw + 12,
                                  plain.mutableBytes);
  mbedtls_gcm_free(&g);
  memset(key, 0, sizeof(key));
  return rc == 0 ? plain : nil;
}
static NSURL *VBPlaylistURL(NSString *file, NSURL *base) {
  NSURL *url = file.length ? [[NSURL URLWithString:file relativeToURL:base] absoluteURL] : nil;
  NSString *scheme = [url.scheme lowercaseString];
  return url.host.length && ([scheme isEqualToString:@"https"] || [scheme isEqualToString:@"http"]) ? url : nil;
}

+ (CVHTTPTask *)playlist:(NSDictionary *)source completion:(void (^)(NSArray *, NSError *))completion {
  NSString *referer = CVStr(source[@"referer"]) ?: @"https://vidbox.cx/";
  NSString *address = CVStr(source[@"url"]);
  return [CVHTTP get:address headers:VBHeaders(referer) completion:^(NSInteger status, NSData *body, NSDictionary *headers, NSError *error) {
    if (error || status < 200 || status >= 300) {
      completion(nil, error ?: VBError(@"Zdroj není dostupný.", @"The source is unavailable."));
      return;
    }
    id json = [CVUtils JSONObjectFromData:body];
    NSDictionary *root = CVDict(json);
    NSArray *entries = CVArr(root[@"playlist"]) ?: CVArr(json);
    if (!entries && root)
      entries = @[root];
    NSURL *base = [NSURL URLWithString:CVStr(headers[@"cv-final-url"]) ?: address];
    NSMutableArray *sources = [NSMutableArray array];
    for (id entry in entries) {
      NSDictionary *item = CVDict(entry);
      NSMutableArray *tracks = [NSMutableArray array];
      NSMutableSet *seen = [NSMutableSet set];
      for (id raw in CVArr(item[@"tracks"]) ?: CVArr(root[@"tracks"])) {
        NSDictionary *track = CVDict(raw);
        NSString *kind = [CVStr(track[@"kind"]) lowercaseString];
        if (kind.length && ![kind isEqualToString:@"captions"] && ![kind isEqualToString:@"subtitles"])
          continue;
        NSURL *url = VBPlaylistURL(CVStr(track[@"file"]), base);
        if (!url || [seen containsObject:url.absoluteString])
          continue;
        [seen addObject:url.absoluteString];
        NSString *label = CVStr(track[@"label"]);
        if (!label.length)
          label = [NSString stringWithFormat:@"%@ %lu", VBText(@"Titulky", @"Subtitles"), (unsigned long)tracks.count + 1];
        [tracks addObject:@{@"url": url.absoluteString, @"name": label, @"default": @(CVBool(track[@"default"]))}];
        if (tracks.count == 32)
          break;
      }
      NSArray *files = CVArr(item[@"sources"]);
      if (!files.count && CVStr(item[@"file"]).length)
        files = @[item];
      for (id raw in files) {
        NSDictionary *file = CVDict(raw);
        NSURL *url = VBPlaylistURL(CVStr(file[@"file"]), base);
        if (url)
          [sources addObject:@{@"url": url.absoluteString, @"name": CVStr(file[@"label"]) ?: CVStr(source[@"name"]) ?: @"Video",
                               @"referer": referer, @"tracks": tracks}];
      }
    }
    completion(sources, nil);
  }];
}

+ (void)loadBackups:(NSArray *)backups
              index:(NSUInteger)i
              embed:(NSString *)embed
               task:(CVHTTPTask *)task
               done:(void (^)(NSArray *, NSError *))done {
  if (task.isCancelled)
    return;
  if (i >= backups.count) {
    done(nil,
         VBError(
             @"Zdroj momentálně nenabízí přehratelné video. Zkuste to později.",
             @"The source currently has no playable video. Please try later."));
    return;
  }
  NSString *path = CVStr(CVDict(backups[i])[@"url"]);
  NSURL *url = [NSURL URLWithString:path
                      relativeToURL:[NSURL URLWithString:embed]];
  if (![url.scheme isEqualToString:@"https"] &&
      ![url.scheme isEqualToString:@"http"]) {
    [self loadBackups:backups index:i + 1 embed:embed task:task done:done];
    return;
  }
  CVHTTPTask *child =
      [self playlist:@{@"url": url.absoluteString, @"referer": embed, @"name": CVStr(CVDict(backups[i])[@"name"]) ?: @"Video"}
           completion:^(NSArray *sources, NSError *error) {
             if (task.isCancelled)
               return;
             if (sources.count)
               done(sources, nil);
             else
               [self loadBackups:backups
                           index:i + 1
                           embed:embed
                            task:task
                            done:done];
           }];
  task.cancelBlock = ^{
    [child cancel];
  };
}
+ (CVHTTPTask *)resolve:(NSString *)embed
             completion:(void (^)(NSArray *, NSError *))done {
  CVHTTPTask *task = [CVHTTPTask new];
  NSURL *u = [NSURL URLWithString:embed];
  if (![u.host isEqualToString:@"play.xpass.top"]) {
    dispatch_async(dispatch_get_main_queue(), ^{
      if (!task.isCancelled)
        done(nil, VBError(@"Tento poskytovatel zatím nemá nativní přehrávání. "
                          @"Vyberte zdroj Quasar / Theta.",
                          @"This provider does not support native playback "
                          @"yet. Choose Quasar / Theta."));
    });
    return task;
  }
  CVHTTPTask *page = [CVHTTP
             get:embed
         headers:VBHeaders(@"https://vidbox.cx/")
      completion:^(NSInteger status, NSData *body, NSDictionary *headers,
                   NSError *error) {
        if (task.isCancelled)
          return;
        NSString *html = [[NSString alloc] initWithData:body
                                               encoding:NSUTF8StringEncoding]
                             ?: @"";
        NSString *path = VBMatch(html, @"var\\s+dataUrl\\s*=\\s*\"([^\"]+)\"");
        NSURL *dataURL =
            path.length ? [NSURL URLWithString:path relativeToURL:u] : nil;
        if (error || status != 200 || ![dataURL.host isEqualToString:u.host]) {
          done(nil, error
                        ?: VBError(@"Poskytovatel není dostupný.",
                                   @"The video provider is unavailable."));
          return;
        }
        CVHTTPTask *data = [CVHTTP
                   get:dataURL.absoluteString
               headers:VBHeaders(embed)
            completion:^(NSInteger code, NSData *response, NSDictionary *h,
                         NSError *failure) {
              if (task.isCancelled)
                return;
              NSString *text =
                  [[NSString alloc] initWithData:response
                                        encoding:NSUTF8StringEncoding]
                      ?: @"";
              NSData *plain = [self decode:text url:dataURL];
              NSArray *backups =
                  plain ? CVArr([CVUtils JSONObjectFromData:plain]) : nil;
              if (failure || code != 200 || !backups.count) {
                done(nil,
                     failure
                         ?: VBError(@"Zdroj změnil přehrávání nebo video není "
                                    @"dostupné.",
                                    @"The provider changed its playback format "
                                    @"or the video is unavailable."));
                return;
              }
              NSMutableArray *sources = [NSMutableArray array];
              for (NSDictionary *entry in backups) {
                NSString *path = CVStr(CVDict(entry)[@"url"]);
                NSURL *address = path.length ? [NSURL URLWithString:path
                                                      relativeToURL:u]
                                             : nil;
                if (![address.host isEqualToString:u.host])
                  continue;
                [sources addObject:@{
                  @"url" : address.absoluteString,
                  @"name" : CVStr(entry[@"name"]) ?: @"Video",
                  @"referer" : embed,
                  @"playlist" : @YES
                }];
              }
              done(sources, sources.count ? nil
                                          : VBError(@"Žádné zdroje videa.",
                                                    @"No video sources."));
            }];
        task.cancelBlock = ^{
          [data cancel];
        };
      }];
  task.cancelBlock = ^{
    [page cancel];
  };
  return task;
}
+ (NSArray *)library:(NSString *)key {
  return [[NSUserDefaults standardUserDefaults] arrayForKey:key] ?: @[];
}
+ (BOOL)contains:(NSDictionary *)item key:(NSString *)key {
  for (NSDictionary *d in [self library:key])
    if ([d[@"url"] isEqual:item[@"url"]])
      return YES;
  return NO;
}
+ (void)save:(NSArray *)items key:(NSString *)key {
  [[NSUserDefaults standardUserDefaults] setObject:items forKey:key];
  [[NSUserDefaults standardUserDefaults] synchronize];
}
+ (void)toggle:(NSDictionary *)item key:(NSString *)key {
  NSMutableArray *a = [[self library:key] mutableCopy];
  BOOL had = [self contains:item key:key];
  for (NSInteger i = (NSInteger)a.count - 1; i >= 0; i--)
    if ([CVDict(a[i])[@"url"] isEqual:item[@"url"]])
      [a removeObjectAtIndex:i];
  if (!had)
    [a insertObject:item atIndex:0];
  [self save:a key:key];
}
+ (void)remember:(NSDictionary *)item {
  NSMutableArray *a = [[self library:@"VBHistory"] mutableCopy];
  for (NSInteger i = (NSInteger)a.count - 1; i >= 0; i--)
    if ([CVDict(a[i])[@"url"] isEqual:item[@"url"]])
      [a removeObjectAtIndex:i];
  [a insertObject:item atIndex:0];
  while (a.count > 100)
    [a removeLastObject];
  [self save:a key:@"VBHistory"];
}
@end
