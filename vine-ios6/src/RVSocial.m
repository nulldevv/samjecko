#import "RVSocial.h"
#import "RVAuth.h"
#import "RVCommon.h"
#import "RVWebSocket.h"
#import "RVDivine.h"

@implementation RVSocial
+ (NSMutableDictionary *)followingCache { static NSMutableDictionary *cache;static dispatch_once_t once;dispatch_once(&once,^{cache=[NSMutableDictionary dictionary];});return cache; }
+ (NSDictionary *)currentProfile {
    NSString *account=[RVAuth publicKey];if(!account)return nil;
    NSString *key=[account stringByAppendingString:@":profile"];
    @synchronized(self){
        NSArray *cached=[self followingCache][key];if(cached && -[(NSDate *)cached[1] timeIntervalSinceNow]<5)return cached[0];
        NSArray *events=[self events:@{@"authors":@[account],@"kinds":@[@0],@"limit":@1} error:NULL];
        NSString *content=events.count ? RVStr(events[0][@"content"]) : nil;
        NSData *data=[content dataUsingEncoding:NSUTF8StringEncoding];
        NSDictionary *profile=data ? RVDict([NSJSONSerialization JSONObjectWithData:data options:0 error:NULL]) : nil;
        if(profile)[self followingCache][key]=@[profile,[NSDate date]];
        return profile ?: (cached ? cached[0] : nil);
    }
}
+ (BOOL)isFollowing:(NSString *)pubkey {
    NSString *account=[RVAuth publicKey];if(!account || [account isEqual:pubkey])return NO;
    @synchronized(self){
        NSArray *cached=[self followingCache][account];
        if(cached && -[(NSDate *)cached[1] timeIntervalSinceNow]<5)return [cached[0] containsObject:pubkey];
        NSArray *events=[self events:@{@"authors":@[account],@"kinds":@[@3],@"limit":@1} error:NULL];
        if(!events)return cached ? [cached[0] containsObject:pubkey] : NO;
        NSMutableSet *contacts=[NSMutableSet set];for(NSArray *tag in RVArr(events.count ? events[0][@"tags"] : nil))if(tag.count>1 && [tag[0] isEqual:@"p"])[contacts addObject:tag[1]];
        [self followingCache][account]=@[contacts,[NSDate date]];return [contacts containsObject:pubkey];
    }
}
+ (NSSet *)confirmedDeletedIDs {
    NSMutableSet *ids=[NSMutableSet set];for(NSDictionary *event in [self recentConfirmedEvents])if([event[@"kind"] integerValue]==5)
        for(NSArray *tag in RVArr(event[@"tags"]))if(tag.count>1 && [tag[0] isEqual:@"e"])[ids addObject:tag[1]];
    return ids;
}
+ (BOOL)waitForReplacement:(NSDictionary *)event error:(NSError **)error {
    NSTimeInterval delay=RVLong(event[@"created_at"])+1-[[NSDate date] timeIntervalSince1970];
    if(delay>2){if(error)*error=RVMakeError(409,L(@"SocialUnconfirmed"));return NO;}
    if(delay>0)[NSThread sleepForTimeInterval:delay];return YES;
}
+ (NSArray *)recentConfirmedEvents {
    NSString *key=[@"RVConfirmedEvents:" stringByAppendingString:[RVAuth publicKey] ?: @""];
    return RVArr([[NSUserDefaults standardUserDefaults] objectForKey:key]) ?: @[];
}
+ (NSArray *)mergeConfirmed:(NSArray *)remote filters:(NSArray *)filters {
    NSMutableDictionary *unique=[NSMutableDictionary dictionary];
    for(NSDictionary *event in remote)if(event[@"id"])unique[event[@"id"]]=event;
    for(NSDictionary *event in [self recentConfirmedEvents]){
        BOOL accepted=NO;
        for(NSDictionary *filter in filters){
            if(filter[@"authors"] && ![RVArr(filter[@"authors"]) containsObject:event[@"pubkey"]])continue;
            if(filter[@"kinds"] && ![RVArr(filter[@"kinds"]) containsObject:event[@"kind"]])continue;
            if(filter[@"ids"] && ![RVArr(filter[@"ids"]) containsObject:event[@"id"]])continue;
            BOOL matched=YES;
            for(NSString *name in filter)if([name hasPrefix:@"#"]){
                BOOL found=NO;
                for(NSArray *tag in RVArr(event[@"tags"]))if(tag.count>1 && [tag[0] isEqual:[name substringFromIndex:1]] && [RVArr(filter[name]) containsObject:tag[1]])found=YES;
                if(!found){matched=NO;break;}
            }
            if(matched){accepted=YES;break;}
        }
        if(accepted)unique[event[@"id"]]=event;
    }
    NSArray *ordered=[[unique allValues] sortedArrayUsingComparator:^NSComparisonResult(NSDictionary *a,NSDictionary *b){
        NSComparisonResult time=[@(RVLong(b[@"created_at"])) compare:@(RVLong(a[@"created_at"]))];
        return time==NSOrderedSame ? [RVStr(a[@"id"]) compare:RVStr(b[@"id"])] : time;
    }];
    NSUInteger maximum=0;for(NSDictionary *filter in filters)maximum+=MIN((NSUInteger)1000,[filter[@"limit"] unsignedIntegerValue] ?: 1000);
    return ordered.count>maximum ? [ordered subarrayWithRange:NSMakeRange(0,maximum)] : ordered;
}
+ (NSArray *)localPublishedEvents {
    NSString *key=[@"RVPublishedEvents:" stringByAppendingString:[RVAuth publicKey] ?: @""];
    NSArray *saved=RVArr([[NSUserDefaults standardUserDefaults] objectForKey:key]);if(saved)return saved;
    NSDictionary *last=RVDict([[NSUserDefaults standardUserDefaults] objectForKey:@"RVLastPublishedEvent"]);
    return [last[@"pubkey"] isEqual:[RVAuth publicKey]] && [last[@"kind"] integerValue]==34236 ? @[last] : @[];
}
+ (NSDictionary *)interactionStates:(NSArray *)videos
{
    NSString *account=[RVAuth publicKey];if(!account.length || !videos.count)return @{};
    NSMutableArray *ids=[NSMutableArray array],*coordinates=[NSMutableArray array];
    NSMutableDictionary *coordinateToID=[NSMutableDictionary dictionary];
    for(NSDictionary *video in videos){
        NSString *identifier=RVStr(video[@"id"]);if(!identifier)continue;[ids addObject:identifier];
        if(RVStr(video[@"d_tag"]).length && RVStr(video[@"pubkey"]).length){
            NSString *coordinate=[NSString stringWithFormat:@"%@:%@:%@",video[@"kind"] ?: @34236,video[@"pubkey"],video[@"d_tag"]];
            [coordinates addObject:coordinate];coordinateToID[coordinate]=identifier;
        }
    }
    if(!ids.count)return @{};
    NSMutableArray *filters=[NSMutableArray arrayWithObject:@{@"authors":@[account],@"kinds":@[@7,@16],@"#e":ids,@"limit":@1000}];
    if(coordinates.count)[filters addObject:@{@"authors":@[account],@"kinds":@[@7,@16],@"#a":coordinates,@"limit":@1000}];
    NSError *error=nil;NSArray *events=[self eventsFilters:filters error:&error];if(!events)return @{};
    NSMutableArray *reactionIDs=[NSMutableArray array];for(NSDictionary *event in events)if(RVStr(event[@"id"]))[reactionIDs addObject:event[@"id"]];
    NSMutableSet *deleted=[NSMutableSet set];
    if(reactionIDs.count){
        NSArray *deletions=[self events:@{@"authors":@[account],@"kinds":@[@5],@"#e":reactionIDs,@"limit":@1000} error:&error];
        if(!deletions)return @{};
        for(NSDictionary *event in deletions)for(NSArray *tag in RVArr(event[@"tags"]))if(tag.count>1 && [tag[0] isEqual:@"e"])[deleted addObject:tag[1]];
    }
    NSMutableDictionary *states=[NSMutableDictionary dictionary];
    for(NSDictionary *event in events){
        if(![event[@"pubkey"] isEqual:account] || [deleted containsObject:event[@"id"]])continue;
        if([event[@"kind"] integerValue]==7 && [event[@"content"] isEqual:@"-"])continue;
        NSString *target=nil;
        for(NSArray *tag in RVArr(event[@"tags"]))if(tag.count>1){
            if([tag[0] isEqual:@"e"] && [ids containsObject:tag[1]])target=tag[1];
            if([tag[0] isEqual:@"a"] && coordinateToID[tag[1]])target=coordinateToID[tag[1]];
        }
        if(!target)continue;
        NSMutableDictionary *state=states[target];if(!state){state=[NSMutableDictionary dictionary];states[target]=state;}
        state[[event[@"kind"] integerValue]==7 ? @"like" : @"repost"]=event[@"id"];
    }
    return states;
}
+ (BOOL)deleteOwnEvent:(NSDictionary *)event error:(NSError **)error
{
    if(![event[@"pubkey"] isEqual:[RVAuth publicKey]] || RVStr(event[@"id"]).length!=64)return NO;
    NSMutableArray *tags=[NSMutableArray arrayWithArray:@[@[@"e",event[@"id"]],@[@"k",RVStr(event[@"kind"]) ?: @""]]];
    if([event[@"kind"] integerValue]>=30000){
        for(NSArray *tag in RVArr(event[@"tags"]))if(tag.count>1 && [tag[0] isEqual:@"d"])
            [tags addObject:@[@"a",[NSString stringWithFormat:@"%@:%@:%@",event[@"kind"],event[@"pubkey"],tag[1]]]];
    }
    return [self publishKind:5 content:@"" tags:tags error:error]!=nil;
}
+ (BOOL)updateProfile:(NSDictionary *)changes error:(NSError **)error
{
    @synchronized(self) {
        NSString *account = [RVAuth publicKey];
        if (!account) return NO;
        NSArray *events = [self events:@{@"authors":@[account],@"kinds":@[@0],@"limit":@1} error:error];
        if (!events) return NO;
        NSMutableDictionary *profile = [NSMutableDictionary dictionary];
        if(!events.count){
            NSDictionary *user=[RVDivine userForPubkey:account refresh:YES error:error];
            if(!user)return NO;
            for(NSString *key in RVDict(user[@"profile"])){
                id value=user[@"profile"][key];if([value isKindOfClass:[NSString class]])profile[key]=value;
            }
        }
        if (events.count) {
            NSString *content = RVStr(events[0][@"content"]);
            NSData *data = [content dataUsingEncoding:NSUTF8StringEncoding];
            NSDictionary *old = data ? RVDict([NSJSONSerialization JSONObjectWithData:data options:0 error:NULL]) : nil;
            if (!old) { if(error)*error=RVMakeError(409,L(@"SocialUnconfirmed")); return NO; }
            [profile addEntriesFromDictionary:old];
        }
        for (NSString *key in changes) {
            if (![@[@"name",@"display_name",@"about",@"picture",@"website",@"banner"] containsObject:key] ||
                ![changes[key] isKindOfClass:[NSString class]]) return NO;
            profile[key] = changes[key];
        }
        NSData *data = [NSJSONSerialization dataWithJSONObject:profile options:0 error:error];
        return data && [self waitForReplacement:events.count ? events[0] : nil error:error] && [self publishKind:0 content:[[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding] tags:@[] error:error] != nil;
    }
}
+ (BOOL)follow:(NSString *)target enabled:(BOOL)enabled error:(NSError **)error
{
    @synchronized (self) {
        NSString *account = [RVAuth publicKey];
        if (target.length != 64 || !account.length || [target isEqual:account]) return NO;
        NSArray *events = [self events:@{@"authors":@[account],@"kinds":@[@3],@"limit":@1} error:error];
        if (!events) return NO;
        NSDictionary *old = events.count ? events[0] : nil;
        NSDictionary *list = RVDict([RVDivine get:[NSString stringWithFormat:@"/api/users/%@/following?limit=1000",account] error:error]);
        if (!list || !RVArr(list[@"following"]) || RVLong(list[@"total"]) > 1000) return NO;
        NSMutableArray *tags = [NSMutableArray array];
        NSMutableSet *contacts = [NSMutableSet set];
        BOOL hadTarget=NO;
        for (NSArray *tag in RVArr(old[@"tags"])) {
            if (![tag isKindOfClass:[NSArray class]] || !tag.count) continue;
            if ([tag[0] isEqual:@"p"] && tag.count > 1) {
                [contacts addObject:tag[1]];
                if ([tag[1] isEqual:target]) {hadTarget=YES;if(enabled)[tags addObject:tag];continue;}
            }
            [tags addObject:tag];
        }
        // Refuse a relay snapshot missing contacts known to the API.
        BOOL confirmed=NO;for(NSDictionary *event in [self recentConfirmedEvents])if([event[@"id"] isEqual:old[@"id"]])confirmed=YES;
        for (NSString *key in RVArr(list[@"following"])) if (!confirmed && ![contacts containsObject:key]) {
            if(error)*error=RVMakeError(409,L(@"SocialUnconfirmed")); return NO;
        }
        if (enabled && !hadTarget) [tags addObject:@[@"p",target]];
        return [self waitForReplacement:old error:error] && [self publishKind:3 content:RVStr(old[@"content"]) ?: @"" tags:tags error:error] != nil;
    }
}
+ (RVWebSocket *)connection:(NSError **)error
{
    RVWebSocket *socket = [RVWebSocket new];
    if (![socket connectToURL:[NSURL URLWithString:@"wss://relay.divine.video/"] origin:@"https://divine.video"
        userAgent:@"Revine/0.2.0" verify:YES error:error]) return nil;
    return socket;
}
+ (BOOL)send:(NSArray *)message socket:(RVWebSocket *)socket error:(NSError **)error
{
    NSData *data = [NSJSONSerialization dataWithJSONObject:message options:0 error:error];
    return data && [socket sendText:[[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding] error:error];
}
+ (NSDictionary *)publishKind:(NSInteger)kind content:(NSString *)content tags:(NSArray *)tags error:(NSError **)error
{
    NSDictionary *event = [RVAuth signEventKind:kind content:content tags:tags error:error];
    if (!event) return nil;
    RVWebSocket *socket = [self connection:error];
    if (!socket) return nil;
    @try {
        if (![self send:@[@"EVENT",event] socket:socket error:error]) return nil;
        NSDate *deadline = [NSDate dateWithTimeIntervalSinceNow:25];
        while ([deadline timeIntervalSinceNow] > 0) {
            BOOL closed = NO;
            NSArray *messages = [socket readMessages:&closed error:error];
            for (NSData *data in messages) {
                NSArray *reply = RVArr([NSJSONSerialization JSONObjectWithData:data options:0 error:NULL]);
                if (reply.count >= 3 && [reply[0] isEqual:@"OK"] && [reply[1] isEqual:event[@"id"]]) {
                    if ([reply[2] isKindOfClass:[NSNumber class]] && [reply[2] boolValue]) {
                        @synchronized(self){
                            if(kind==3)[[self followingCache] removeObjectForKey:event[@"pubkey"]];
                            if(kind==0)[[self followingCache] removeObjectForKey:[event[@"pubkey"] stringByAppendingString:@":profile"]];
                            NSString *recentKey=[@"RVConfirmedEvents:" stringByAppendingString:event[@"pubkey"]];
                            NSMutableArray *recent=[[self recentConfirmedEvents] mutableCopy];
                            BOOL duplicate=NO;for(NSDictionary *saved in recent)if([saved[@"id"] isEqual:event[@"id"]])duplicate=YES;
                            if(!duplicate)[recent addObject:event];
                            if(recent.count>200)[recent removeObjectsInRange:NSMakeRange(0,recent.count-200)];
                            [[NSUserDefaults standardUserDefaults] setObject:recent forKey:recentKey];
                            NSMutableArray *local=[[self localPublishedEvents] mutableCopy];
                            if(kind==34236){[local addObject:event];if(local.count>100)[local removeObjectAtIndex:0];}
                            if(kind==5){
                                NSMutableSet *removed=[NSMutableSet set];for(NSArray *tag in tags)if(tag.count>1 && [tag[0] isEqual:@"e"])[removed addObject:tag[1]];
                                for(NSInteger i=(NSInteger)local.count-1;i>=0;i--)if([removed containsObject:local[(NSUInteger)i][@"id"]])[local removeObjectAtIndex:(NSUInteger)i];
                            }
                            NSString *key=[@"RVPublishedEvents:" stringByAppendingString:event[@"pubkey"]];
                            [[NSUserDefaults standardUserDefaults] setObject:local forKey:key];
                        }
                        return event;
                    }
                    NSString *reason=reply.count>3 ? RVStr(reply[3]) : nil;
                    if(reason.length>300)reason=[reason substringToIndex:300];
                    RVLog(@"PUBLISH_REJECTED id=%@ reason=%@",event[@"id"],reason ?: @"");
                    if (error) *error = RVMakeError(403, reason.length ? [NSString stringWithFormat:@"%@ %@",L(@"SocialRejected"),reason] : L(@"SocialRejected"));
                    return nil;
                }
            }
            if (closed || (error && *error)) break;
        }
        if (error && !*error) *error = RVMakeError(RVErrorTimeout,L(@"SocialUnconfirmed"));
        return nil;
    } @finally { [socket close]; }
}
+ (NSArray *)events:(NSDictionary *)filter error:(NSError **)error
{
    return [self eventsFilters:@[filter] error:error];
}
+ (NSArray *)eventsFilters:(NSArray *)filters error:(NSError **)error
{
    RVWebSocket *socket = [self connection:error];
    if (!socket) return nil;
    [socket.socket setReadTimeoutMs:3000];
    NSString *subscription = [[NSUUID UUID] UUIDString];
    NSMutableArray *events = [NSMutableArray array];
    @try {
        NSMutableArray *request=[NSMutableArray arrayWithObjects:@"REQ",subscription,nil];[request addObjectsFromArray:filters];
        if (![self send:request socket:socket error:error]) return nil;
        NSDate *deadline = [NSDate dateWithTimeIntervalSinceNow:8];
        while ([deadline timeIntervalSinceNow] > 0) {
            BOOL closed = NO;
            for (NSData *data in [socket readMessages:&closed error:error]) {
                NSArray *reply = RVArr([NSJSONSerialization JSONObjectWithData:data options:0 error:NULL]);
                if (reply.count < 2 || ![reply[1] isEqual:subscription]) continue;
                if ([reply[0] isEqual:@"EOSE"]) return [self mergeConfirmed:events filters:filters];
                if ([reply[0] isEqual:@"EVENT"] && reply.count > 2 && RVDict(reply[2])) {
                    [events addObject:reply[2]];
                    if (events.count > 1000) { if(error)*error=RVMakeError(413,L(@"SocialUnconfirmed")); return nil; }
                }
            }
            if (closed || (error && *error)) break;
        }
        if (error && !*error) *error = RVMakeError(RVErrorTimeout,L(@"SocialUnconfirmed"));
        return nil; // An incomplete read must never overwrite a contact list.
    } @finally { [socket close]; }
}
@end
