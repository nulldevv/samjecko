#import "SHRegressionTests.h"
#import "SHCommon.h"
#import "SHModels.h"
#import "SHSettings.h"
#import "SHInstagram.h"
#import "SHThreadViewController.h"
#import "SHReelsViewController.h"
#import "SHRequestPolicy.h"
#import "SHVoiceDecoder.h"
#import "SHUtils.h"
#import <QuartzCore/QuartzCore.h>

@interface NSObject (SHRegressionSelectors)
- (BOOL)shouldHandleBubbleTouchInView:(UIView *)view;
- (BOOL)canUnsend:(SHDirectMessage *)message;
- (NSString *)timeTextFor:(SHDirectMessage *)message;
- (void)applyLocalMessageFailure:(SHDirectMessage *)message;
- (void)applyReactionResultForMessage:(SHDirectMessage *)message liked:(BOOL)liked account:(NSString *)account confirmed:(BOOL)confirmed;
- (NSString *)copyTextOf:(SHDirectMessage *)message;
- (BOOL)applyNewestPage:(SHDirectThread *)thread cursor:(NSString *)cursor;
- (void)configureWithMessage:(SHDirectMessage *)m outgoing:(BOOL)outgoing sender:(SHUser *)sender showAvatar:(BOOL)showAvatar width:(CGFloat)width playing:(BOOL)playing progress:(CGFloat)progress timeText:(NSString *)timeText;
+ (CGFloat)heightForMessage:(SHDirectMessage *)message width:(CGFloat)width;
@end

@interface SHInstagram (SHLoginRegression)
+ (BOOL)debugLoginContextParsing;
+ (BOOL)debugReelsCursorParsing;
@end

@interface SHReelsViewController (SHPagingRegression)
- (void)pageSettled;
- (void)addPosts:(NSArray *)posts;
@end

@implementation SHRegressionTests
+ (void)run {
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    id previousId = [defaults objectForKey:@"userId"];
    NSMutableArray *checks = [NSMutableArray array];
    void (^check)(NSString *, BOOL) = ^(NSString *name, BOOL passed) { [checks addObject:@{@"name":name,@"passed":@(passed)}]; };
    @try {
        check(@"Login extracts a literal context from the exact action", [SHInstagram debugLoginContextParsing]);
        check(@"Reels use advancing nested or root cursors and respect the end flag", [SHInstagram debugReelsCursorParsing]);
        NSMutableArray *requested = [NSMutableArray array];
        __block BOOL interrupted = NO;
        SHReelsViewController *reels = [[SHReelsViewController alloc] initWithLoader:^SHHTTPTask *(NSString *cursor, SHFeedCompletion done) {
            [requested addObject:cursor ?: @"start"];
            if (!cursor) {
                done(@[], @"page-2", nil);
            } else if (!interrupted) {
                interrupted = YES;
                done(nil, nil, SHMakeError(SHErrorBadResponse, @"fixture error"));
            } else {
                SHPost *reel = [[SHPost alloc] init];
                reel.pk = @"fixture-reel";
                reel.videoURL = @"https://example.com/video.mp4";
                done(@[reel], @"page-2", nil);
            }
            return nil;
        }];
        (void)reels.view;
        check(@"Reels advance past an empty first page and stop after an error",
              [requested isEqual:@[@"start", @"page-2"]]);
        [reels pageSettled];
        check(@"Reels retry at the bottom and stop a repeated cursor",
              [requested isEqual:@[@"start", @"page-2", @"page-2"]] &&
              [[reels valueForKey:@"posts"] count] == 1);
        SHPost *cachedReel = [[reels valueForKey:@"posts"] firstObject];
        SHPost *renewedReel = [[SHPost alloc] init];
        renewedReel.pk = cachedReel.pk;
        renewedReel.videoURL = @"https://example.com/video.mp4?fresh=1";
        [reels addPosts:@[renewedReel]];
        check(@"A refreshed duplicate Reel replaces its expired video URL without duplicating the row",
              [[reels valueForKey:@"posts"] count] == 1 &&
              [[[[reels valueForKey:@"posts"] firstObject] videoURL] isEqual:renewedReel.videoURL]);
        [SHSettings setUserId:@"10000000001"];
        SHDirectThread *thread = [[SHDirectThread alloc] init]; thread.threadId = @"34028236684171031231231231233331238762";
        SHThreadViewController *controller = [[SHThreadViewController alloc] initWithThread:thread];
        SHDirectMessage *message = [SHDirectMessage fromJSON:@{@"item_id":@"30076213210116812312341061613568",@"item_type":@"text",@"user_id":@10000000002LL,@"text":@"Česká zpráva — Hello",@"client_context":@"original-context",@"reactions":@{@"likes":@[@{@"sender_id":@10000000002LL}],@"emojis":@[@{@"sender_id":@"10000000002",@"emoji":@"❤"},@{@"sender_id":@"10000000003",@"emoji":@"😂"}]}}];
        check(@"64-bit sender IDs retain their decimal identity",[message.senderPk isEqualToString:@"10000000002"]);
        check(@"Other participant cannot be unsent",![controller canUnsend:message]);
        [SHSettings setUserId:@"10000000002"];
        check(@"Open thread uses refreshed account identity",[controller canUnsend:message]);
        check(@"Heart sources deduplicate without counting other emoji",message.heartUserIds.count==1 && message.likedByMe);
        SHDirectMessage *alternate = [SHDirectMessage fromJSON:@{@"item_id":@"alternate",@"item_type":@"text",@"sender_id":@"10000000002"}];
        check(@"Alternate sender field recognized",[alternate.senderPk isEqualToString:message.senderPk]);
        NSDictionary *create = [SHInstagram directReactionFieldsForMessage:message thread:thread.threadId liked:YES];
        NSDictionary *remove = [SHInstagram directReactionFieldsForMessage:message thread:thread.threadId liked:NO];
        check(@"Reaction preserves large message and thread IDs",[[create objectForKey:@"item_id"] isEqual:message.pk] && [[SHUtils JSONObjectFromData:[[create objectForKey:@"thread_ids"] dataUsingEncoding:NSUTF8StringEncoding]] isEqual:@[thread.threadId]]);
        check(@"Create/remove protocol and reply context",[[create objectForKey:@"reaction_status"] isEqual:@"created"] && [[remove objectForKey:@"reaction_status"] isEqual:@"deleted"] && [[create objectForKey:@"original_message_client_context"] isEqual:message.clientContext]);
        check(@"One mutation token identifies a reaction",[[create objectForKey:@"client_context"] isEqual:[create objectForKey:@"mutation_token"]] && [[create objectForKey:@"client_context"] isEqual:[create objectForKey:@"offline_threading_id"]]);
        // #81: the socket updates this item before its reaction POST completes.
        SHDirectMessage *replacement = [SHDirectMessage fromJSON:@{@"item_id":message.pk,
            @"item_type":@"text", @"sender_id":message.senderPk, @"reactions":@{@"likes":@[@{@"sender_id":@"10000000003"}]}}];
        replacement.reactionPending = YES;
        message.reactionPending = YES;
        [controller setValue:[NSMutableArray arrayWithObject:replacement] forKey:@"messages"];
        [controller applyReactionResultForMessage:message liked:YES account:message.senderPk confirmed:YES];
        check(@"Reaction completion updates a replaced row and preserves other participants",
              replacement.likedByMe && replacement.heartUserIds.count == 2 &&
              !replacement.reactionPending && !message.reactionPending);
        replacement.reactionPending = YES;
        [controller applyReactionResultForMessage:message liked:NO account:message.senderPk confirmed:NO];
        check(@"A rejected reaction leaves current server state and unlocks the row",
              replacement.likedByMe && replacement.heartUserIds.count == 2 && !replacement.reactionPending);
        [controller applyReactionResultForMessage:message liked:NO account:message.senderPk confirmed:YES];
        check(@"Confirmed unlike removes only the current account from the latest row",
              !replacement.likedByMe && [replacement.heartUserIds isEqual:@[@"10000000003"]]);
        [controller applyReactionResultForMessage:message liked:YES account:@"10000000004" confirmed:YES];
        check(@"A late reaction from another account cannot change the current row",
              [replacement.heartUserIds isEqual:@[@"10000000003"]]);
        NSDictionary *textFields = [SHInstagram directTextFieldsForText:@"Česká zpráva" toThread:thread.threadId replyTo:message];
        check(@"Text broadcast syncs client context, mutation token and offline threading ID",
              [[textFields objectForKey:@"client_context"] isEqual:[textFields objectForKey:@"mutation_token"]] &&
              [[textFields objectForKey:@"client_context"] isEqual:[textFields objectForKey:@"offline_threading_id"]] &&
              [[textFields objectForKey:@"client_context"] length] >= 18);
        check(@"Text broadcast preserves action, thread and reply context",
              [[textFields objectForKey:@"action"] isEqual:@"send_item"] &&
              [[textFields objectForKey:@"text"] isEqual:@"Česká zpráva"] &&
              [[textFields objectForKey:@"thread_ids"] isEqual:[NSString stringWithFormat:@"[%@]", thread.threadId]] &&
              [[textFields objectForKey:@"replied_to_item_id"] isEqual:message.pk] &&
              [[textFields objectForKey:@"replied_to_client_context"] isEqual:message.clientContext]);
        SHDirectMessage *echo = [[SHDirectMessage alloc] init];
        echo.pk = @"local-test";
        echo.senderPk = message.senderPk;
        echo.text = message.text;
        echo.clientContext = @"pending-context";
        echo.timestamp = [NSDate date];
        echo.sending = YES;
        message.timestamp = [echo.timestamp dateByAddingTimeInterval:-2];
        [controller setValue:[NSMutableArray arrayWithObject:echo] forKey:@"messages"];
        thread.messages = @[message];
        [controller applyNewestPage:thread cursor:nil];
        check(@"An identical message with a different client context keeps the pending echo",
              [[controller valueForKey:@"messages"] count] == 2);
        thread.messages = @[];
        [controller applyNewestPage:thread cursor:nil];
        check(@"An empty fetch does not erase known messages", [[controller valueForKey:@"messages"] count] == 2);
        SHDirectMessage *confirmed = [SHDirectMessage fromJSON:@{@"item_id":@"confirmed", @"item_type":@"text",
            @"sender_id":message.senderPk, @"text":echo.text, @"client_context":echo.clientContext}];
        confirmed.timestamp = echo.timestamp;
        thread.messages = @[confirmed, message];
        [controller applyNewestPage:thread cursor:nil];
        check(@"A matching client context replaces the pending echo once",
              [[controller valueForKey:@"messages"] isEqual:@[message, confirmed]]);
        // #91: delayed history used to erase an accepted echo after two minutes.
        echo.sending = NO;
        echo.timestamp = [NSDate dateWithTimeIntervalSinceNow:-300];
        [controller setValue:[NSMutableArray arrayWithObject:echo] forKey:@"messages"];
        thread.messages = @[];
        [controller applyNewestPage:thread cursor:nil];
        check(@"An unconfirmed outgoing message survives the old two-minute expiry",
              [[controller valueForKey:@"messages"] isEqual:@[echo]]);
        check(@"An unconfirmed outgoing message has an explicit status",
              [[controller timeTextFor:echo] isEqual:L(@"Unconfirmed")]);
        SHDirectMessage *laterSameText = [SHDirectMessage fromJSON:@{@"item_id":@"later-same-text",
            @"item_type":@"text", @"sender_id":message.senderPk, @"text":echo.text}];
        laterSameText.timestamp = [NSDate date];
        thread.messages = @[laterSameText];
        [controller applyNewestPage:thread cursor:nil];
        check(@"A later message without context cannot consume an old identical echo",
              [[controller valueForKey:@"messages"] isEqual:@[laterSameText, echo]]);
        confirmed.timestamp = [NSDate date]; // exact identity wins even with clock skew
        thread.messages = @[confirmed, laterSameText];
        [controller applyNewestPage:thread cursor:nil];
        check(@"A late exact client context still confirms the retained message once",
              [[controller valueForKey:@"messages"] isEqual:@[laterSameText, confirmed]]);
        UITextField *draftField = [[UITextField alloc] init];
        [controller setValue:draftField forKey:@"inputField"];
        echo.type = @"text";
        echo.sending = YES;
        echo.sendFailed = NO;
        [controller setValue:[NSMutableArray arrayWithObject:echo] forKey:@"messages"];
        draftField.text = @"A newer draft";
        [controller applyLocalMessageFailure:echo];
        check(@"Failed text keeps both its bubble and a newer draft",
              [[controller valueForKey:@"messages"] isEqual:@[echo]] &&
              [draftField.text isEqual:@"A newer draft"] && !echo.sending && echo.sendFailed);
        check(@"Retained failed text has a failure label and can be copied",
              [[controller timeTextFor:echo] isEqual:L(@"Failed")] &&
              [[controller copyTextOf:echo] isEqual:echo.text]);
        thread.messages = @[];
        [controller applyNewestPage:thread cursor:nil];
        check(@"A history refresh keeps the failed text and its status",
              [[controller valueForKey:@"messages"] isEqual:@[echo]] && echo.sendFailed);
        draftField.text = @"";
        [controller applyLocalMessageFailure:echo];
        check(@"Failed text returns to an empty composer without a duplicate bubble",
              [[controller valueForKey:@"messages"] count] == 0 && [draftField.text isEqual:echo.text]);
        NSDate *now=[NSDate dateWithTimeIntervalSince1970:1792972800];
        check(@"429 honors Retry-After",[SHRequestPolicy pauseForStatus:429 json:nil headers:@{@"retry-after":@"1200"} now:now]==1200);
        check(@"Spam rejection pauses repeated requests",[SHRequestPolicy pauseForStatus:400 json:@{@"message":@"feedback_required"} headers:nil now:now]>=900);
        check(@"Ordinary errors do not block the account",[SHRequestPolicy pauseForStatus:400 json:@{@"message":@"bad_password"} headers:nil now:now]==0);
        check(@"Credentials policy uses a DNS boundary",[SHRequestPolicy isInstagramURL:[NSURL URLWithString:@"https://i.instagram.com/api/v1/"]] && ![SHRequestPolicy isInstagramURL:[NSURL URLWithString:@"https://evilinstagram.com/api/v1/"]]);
        NSDictionary *auth=@{@"Authorization":@"fixture"}; NSURL *url=[NSURL URLWithString:@"https://i.instagram.com/api/v1/direct_v2/inbox/"];
        [SHRequestPolicy clearForCurrentAccount];
        [SHRequestPolicy observeURL:url status:429 json:nil headers:@{@"retry-after":@"1200"} authenticated:YES];
        check(@"Cooldown prevents further authenticated traffic",[SHRequestPolicy blockedErrorForURL:url headers:auth]!=nil);
        check(@"Cooldown permits sign-in and unrelated downloads",![SHRequestPolicy blockedErrorForURL:url headers:@{}] && ![SHRequestPolicy blockedErrorForURL:[NSURL URLWithString:@"https://example.com/image.jpg"] headers:auth]);
        [SHRequestPolicy clearForCurrentAccount];
        Class cls=NSClassFromString(@"SHBubbleCell");
        CGFloat h=[cls heightForMessage:message width:320];
        UITableViewCell *cell=[[cls alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"regression"];
        cell.frame=CGRectMake(0,0,320,h);
        [cell configureWithMessage:message outgoing:YES sender:nil showAvatar:NO width:320 playing:NO progress:0 timeText:@"19:45"];
        [cell layoutIfNeeded];
        UIButton *reaction=[cell valueForKey:@"reactionButton"];
        UIView *bubble=[cell valueForKey:@"bubble"];
        check(@"Own bubble aligned right and reaction fits row",CGRectGetMaxX(bubble.frame)>300 && !reaction.hidden && CGRectGetMaxY(reaction.frame)<=h && CGRectGetMaxX(reaction.frame)<=320);
        check(@"Reaction pill attaches to the bubble",[reaction backgroundImageForState:UIControlStateNormal]!=nil && reaction.frame.origin.y<CGRectGetMaxY(bubble.frame) && CGRectGetMaxY(reaction.frame)>CGRectGetMaxY(bubble.frame));
        check(@"Single heart hides redundant count",![reaction titleForState:UIControlStateNormal].length);
        UIButton *play=[cell valueForKey:@"voiceButton"];
        UITapGestureRecognizer *bubbleTap=[cell valueForKey:@"bubbleTap"];
        check(@"Voice control excluded from parent tap",![cell shouldHandleBubbleTouchInView:play] && ![cell shouldHandleBubbleTouchInView:play.imageView]);
        check(@"Reaction control excluded from double tap",![cell shouldHandleBubbleTouchInView:reaction]);
        check(@"Bubble content retains normal gestures",[cell shouldHandleBubbleTouchInView:[cell valueForKey:@"textLabel2"]] && bubbleTap.delegate==(id)cell);
        UIGraphicsBeginImageContextWithOptions(cell.bounds.size,YES,1);
        [cell.layer renderInContext:UIGraphicsGetCurrentContext()];
        [UIImagePNGRepresentation(UIGraphicsGetImageFromCurrentImageContext()) writeToFile:[NSTemporaryDirectory() stringByAppendingPathComponent:@"gramify-regression.png"] atomically:YES];
        UIGraphicsEndImageContext();
        NSData *opus=[NSData dataWithContentsOfFile:[[NSBundle mainBundle] pathForResource:@"voice-opus" ofType:@"ogg" inDirectory:@"fixtures"]];
        NSError *decodeError=nil;
        NSURL *decoded=[SHVoiceDecoder decodeOpusData:opus cancelled:^BOOL{return NO;} error:&decodeError];
        NSData *wave=decoded?[NSData dataWithContentsOfURL:decoded]:nil;
        const unsigned char *wav=wave.bytes;
        check(@"Opus fixture decodes to playable 48kHz PCM",wave.length>44 && !memcmp(wav,"RIFF",4) && !memcmp(wav+8,"WAVE",4) && wav[22]==2 && wav[24]==0x80 && wav[25]==0xBB);
        if(decoded)[[NSFileManager defaultManager] removeItemAtURL:decoded error:nil];
        check(@"Cancelled decoder creates no output",[SHVoiceDecoder decodeOpusData:opus cancelled:^BOOL{return YES;} error:nil]==nil);
        check(@"Malformed voice is rejected",[SHVoiceDecoder decodeOpusData:[@"not an opus file" dataUsingEncoding:NSUTF8StringEncoding] cancelled:nil error:nil]==nil);
        NSDictionary *foundation=SHFoundationCompatibilityTest();
        for (NSString *key in foundation) check([@"iOS 5 Foundation: " stringByAppendingString:key],[[foundation objectForKey:key] boolValue]);
    } @catch(NSException *e) { check(e.name,NO); }
    @finally {
        [SHRequestPolicy clearForCurrentAccount];
        if(previousId)[defaults setObject:previousId forKey:@"userId"];else[defaults removeObjectForKey:@"userId"];
        [defaults synchronize];
        [[NSNotificationCenter defaultCenter] postNotificationName:SHAccountIdentityDidChangeNotification object:nil];
    }
    BOOL passed=YES;for(NSDictionary *row in checks)if(![[row objectForKey:@"passed"] boolValue])passed=NO;
    [[SHUtils JSONDataFromObject:@{@"version":[SHUtils appVersion],@"allPassed":@(passed),@"checks":checks}] writeToFile:[NSTemporaryDirectory() stringByAppendingPathComponent:@"gramify-regression.json"] atomically:YES];
}
@end
