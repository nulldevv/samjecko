#import "STFeatureAudit.h"
#import "STProtocol.h"
#import "STScreens.h"

typedef STNHTTPTask * (^STAuditJob)(STResult);
@interface STFeatureAudit : NSObject
@property(nonatomic, strong) NSMutableArray *jobs;
@property(nonatomic, strong) NSMutableDictionary *results;
@property(nonatomic, strong) NSArray *library;
@property(nonatomic, strong) NSArray *friends;
@property(nonatomic, strong) NSArray *groups;
@property(nonatomic, strong) NSArray *sessions;
@property(nonatomic, strong) NSDictionary *details;
@property(nonatomic, strong) STNHTTPTask *running;
@property(nonatomic) NSUInteger index;
@property(nonatomic, copy) NSString *sid;
@end
static STFeatureAudit *STCurrentAudit;
@implementation STFeatureAudit
- (void)add:(NSString *)name job:(STAuditJob)job
{
    [self.jobs addObject:@{@"name" : name, @"run" : [job copy]}];
}
- (void)save
{
    NSMutableDictionary *r = [@{
        @"version" : [ALUtils appVersion],
        @"completed" : @(self.index),
        @"total" : @(self.jobs.count),
        @"status" : self.index >= self.jobs.count ? @"complete" : @"running",
        @"results" : self.results
    } mutableCopy];
    [[ALUtils JSONDataFromObject:r]
        writeToFile:[[ALUtils appDataPath] stringByAppendingPathComponent:@"feature-audit.json"]
         atomically:YES];
}
- (void)next
{
    if (![self.sid isEqualToString:STSID()])
    {
        self.results[@"account"] = @{@"ok" : @NO, @"error" : @"Account changed during audit"};
        self.index = self.jobs.count;
        [self save];
        STCurrentAudit = nil;
        return;
    }
    if (self.index >= self.jobs.count)
    {
        [self save];
        STCurrentAudit = nil;
        return;
    }
    NSDictionary *entry = self.jobs[self.index];
    STAuditJob job = entry[@"run"];
    NSString *name = entry[@"name"];
    __weak STFeatureAudit *weak = self;
    self.running = job(^(id value, NSError *e) {
        STFeatureAudit *self = weak;
        if (!self)
            return;
        NSMutableDictionary *row =
            [@{@"ok" : @(e == nil),
               @"error" : e.localizedDescription ?: @""} mutableCopy];
        if (STNArr(value))
            row[@"count"] = @([STNArr(value) count]);
        else if (STNDict(value))
        {
            NSDictionary *d = STNDict(value);
            for (NSString *key in @[
                     @"items", @"messages", @"comments", @"achievements", @"badges", @"store_items",
                     @"message_sessions", @"chat_room_groups", @"reviews"
                 ])
            {
                NSArray *a = STNArr(d[key]);
                if (a)
                    row[[key stringByAppendingString:@"Count"]] = @(a.count);
            }
            if (d[@"can_post"])
                row[@"canPost"] = @([d[@"can_post"] boolValue]);
            if (d[@"skipped"])
                row[@"skipped"] = d[@"skipped"];
        }
        self.results[name] = row;
        self.index++;
        [self save];
        dispatch_async(dispatch_get_main_queue(), ^{
            [self next];
        });
    });
}
- (void)start
{
    self.sid = STSID();
    self.jobs = [NSMutableArray array];
    self.results = [NSMutableDictionary dictionary];
    __weak STFeatureAudit *weak = self;
    [self add:@"cm-protobuf-boundaries"
          job:^STNHTTPTask *(STResult c) {
              NSDictionary *original = @{
                  @"steamid" : @"76561197960265729",
                  @"jobid_source" : @"18446744073709551615",
                  @"target_job_name" : @"ChatRoom.GetMyChatRoomGroups#1"
              };
              NSData *encoded = STProtoEncode(@"CMsgProtoBufHeader", original);
              NSDictionary *decoded = STProtoDecode(@"CMsgProtoBufHeader", encoded);
              uint8_t malformed[] = {0x62, 0xff, 0xff, 0xff, 0xff, 0x7f};
              BOOL valid = encoded && [decoded[@"steamid"] isEqual:original[@"steamid"]] &&
                           [decoded[@"jobid_source"] isEqual:original[@"jobid_source"]] &&
                           [decoded[@"target_job_name"] isEqual:original[@"target_job_name"]] &&
                           !STProtoDecode(@"CMsgProtoBufHeader", [NSData dataWithBytes:malformed
                                                                                length:sizeof(malformed)]);
              c(
                  @{@"roundTrip" : @(valid)},
                  valid ? nil : ALMakeError(-26, @"Protobuf bounds/precision validation failed"));
              return nil;
          }];
    [self add:@"library"
          job:^STNHTTPTask *(STResult c) {
              return [STServices library:nil
                              completion:^(id a, NSError *e) {
                                  weak.library = STNArr(a);
                                  c(a, e);
                              }];
          }];
    for (NSString *section in @[ @"specials", @"new_releases", @"top_sellers", @"coming_soon" ])
        [self add:[@"store-" stringByAppendingString:section]
              job:^STNHTTPTask *(STResult c) {
                  return [STServices store:section query:@"" filters:@{} page:0 completion:c];
              }];
    [self add:@"search"
          job:^STNHTTPTask *(STResult c) {
              return [STServices store:@"" query:@"Portal" filters:@{} page:0 completion:c];
          }];
    [self add:@"genre-filter"
          job:^STNHTTPTask *(STResult c) {
              return [STServices store:@"" query:@"" filters:@{@"tag" : @19} page:0 completion:c];
          }];
    [self add:@"details"
          job:^STNHTTPTask *(STResult c) {
              return [STServices details:@"620"
                              completion:^(id raw, NSError *e) {
                                  weak.details = STNDict(raw);
                                  c(raw, e);
                              }];
          }];
    [self add:@"catalog-media"
          job:^STNHTTPTask *(STResult c) {
              return [STServices catalog:@[ @{@"appid" : @620} ] completion:c];
          }];
    for (NSNumber *sort in @[ @0, @1, @2 ])
        [self add:[NSString stringWithFormat:@"reviews-%@", sort]
              job:^STNHTTPTask *(STResult c) {
                  return [STServices reviews:@"620"
                                     filters:@{
                                         @"sort" : sort,
                                         @"allLanguages" : @YES,
                                         @"type" : sort
                                     }
                                      cursor:nil
                                  completion:c];
              }];
    [self add:@"news"
          job:^STNHTTPTask *(STResult c) {
              return [STServices news:@"620" completion:c];
          }];
    [self add:@"wishlist"
          job:^STNHTTPTask *(STResult c) {
              return [STServices wishlist:nil completion:c];
          }];
    [self add:@"cart"
          job:^STNHTTPTask *(STResult c) {
              return [STServices cart:c];
          }];
    [self add:@"friends"
          job:^STNHTTPTask *(STResult c) {
              return [STServices friends:nil
                              completion:^(id a, NSError *e) {
                                  weak.friends = STNArr(a);
                                  c(a, e);
                              }];
          }];
    [self add:@"profile"
          job:^STNHTTPTask *(STResult c) {
              return [STServices profile:STSID() completion:c];
          }];
    [self add:@"level"
          job:^STNHTTPTask *(STResult c) {
              return [STServices call:@"Player"
                               method:@"GetSteamLevel"
                               fields:@{@"steamid" : STSID()}
                                 auth:YES
                                write:NO
                           completion:c];
          }];
    [self add:@"badges"
          job:^STNHTTPTask *(STResult c) {
              return [STServices call:@"Player"
                               method:@"GetBadges"
                               fields:@{@"steamid" : STSID()}
                                 auth:YES
                                write:NO
                           completion:c];
          }];
    [self
        add:@"achievements"
        job:^STNHTTPTask *(STResult c) {
            NSString *appid = @"620";
            for (NSDictionary *g in weak.library)
                if ([g[@"has_community_visible_stats"] boolValue] && [g[@"playtime_forever"] doubleValue] > 0)
                {
                    appid = STID(g);
                    break;
                }
            return [STServices achievements:appid steamid:STSID() completion:c];
        }];
    [self add:@"activity"
          job:^STNHTTPTask *(STResult c) {
              return [STServices activity:c];
          }];
    [self add:@"message-sessions"
          job:^STNHTTPTask *(STResult c) {
              return [STServices call:@"FriendMessages"
                  method:@"GetActiveMessageSessions"
                  fields:@{
                      @"only_sessions_with_messages" : @YES
                  }
                  auth:YES
                  write:NO
                  completion:^(id raw, NSError *e) {
                      weak.sessions = STNArr(STNDict(raw)[@"message_sessions"]);
                      c(raw, e);
                  }];
          }];
    [self add:@"message-history"
          job:^STNHTTPTask *(STResult c) {
              NSDictionary *friend = STNDict([weak.friends firstObject]);
              NSString *sid = weak.sessions.count
                                  ? STSIDFromAccount(STNDict(weak.sessions[0])[@"accountid_friend"])
                                  : STNStr(friend[@"steamid"]);
              if (!sid.length)
              {
                  c(@{@"skipped" : @"No friend or existing conversation on this account"}, nil);
                  return nil;
              }
              return [STServices messages:sid completion:c];
          }];
    [self add:@"group-list"
          job:^STNHTTPTask *(STResult c) {
              return [STServices call:@"ChatRoom"
                  method:@"GetMyChatRoomGroups"
                  fields:@{}
                  auth:YES
                  write:NO
                  completion:^(id raw, NSError *e) {
                      NSDictionary *r = STNDict(raw);
                      weak.groups = STNArr(r[@"chat_room_groups"]);
                      c(raw, e);
                  }];
          }];
    [self add:@"profile-comments"
          job:^STNHTTPTask *(STResult c) {
              return [STServices comments:STSID() completion:c];
          }];
    [self add:@"sale-alert-data"
          job:^STNHTTPTask *(STResult c) {
              return [STServices call:@"Wishlist"
                               method:@"GetWishlistItemsOnSale"
                               fields:@{
                                   @"context" : @{@"language" : STLanguage(), @"country_code" : STCountry()},
                                   @"data_request" : @{@"include_assets" : @YES}
                               }
                                 auth:YES
                                write:NO
                           completion:c];
          }];
    [self add:@"local-collections-favorites-cache"
          job:^STNHTTPTask *(STResult c) {
              NSArray *favorites = [STData favorites];
              NSDictionary *collections = [STData collections];
              NSString *key = [NSString stringWithFormat:@"Audit %08X", arc4random()];
              NSString *appid = STID(STNDict([weak.library firstObject])) ?: @"620";
              [STData toggleFavorite:appid];
              BOOL changed = [[STData favorites] containsObject:appid] != [favorites containsObject:appid];
              [STData setValue:favorites key:@"favorites"];
              [STData setCollection:key appids:@[ appid ]];
              BOOL collection = [STNArr([STData collections][key]) containsObject:appid];
              [STData setValue:collections key:@"collections"];
              NSString *noteKey = [@"audit-note-" stringByAppendingString:key];
              [STData setValue:@"Příliš žluťoučký · English" key:noteKey];
              BOOL note = [[STData value:noteKey fallback:@""] isEqualToString:@"Příliš žluťoučký · English"];
              [STData setValue:nil key:noteKey];
              BOOL cache = STNArr([STData cached:[@"library-" stringByAppendingString:STSID()]]) != nil;
              c(
                  @{
                      @"favorite" : @(changed),
                      @"collection" : @(collection),
                      @"note" : @(note),
                      @"offlineCache" : @(cache)
                  },
                  (changed && collection && note && cache)
                      ? nil
                      : ALMakeError(-30, @"Local persistence check failed"));
              return nil;
          }];
    [self save];
    [self next];
}
@end
void STStartFeatureAudit(void)
{
    if (STCurrentAudit)
        return;
    STCurrentAudit = [STFeatureAudit new];
    [STCurrentAudit start];
}
