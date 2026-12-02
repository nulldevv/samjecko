#import "TWAudit.h"
#import "TWCommon.h"
#import "TWPlayback.h"
#import "TWChatMessage.h"
#import "TWChatLayout.h"
#import "TWLinks.h"
#import "TWAuth.h"
#import "TWUtils.h"
#import "TWGridViewController.h"
#import "TWStreamCell.h"
#import "TWPlayerViewController.h"
#import "TWIRC.h"
#import <objc/runtime.h>
#import <AVFoundation/AVFoundation.h>
#include <math.h>
#if __IPHONE_OS_VERSION_MIN_REQUIRED < 60000
@interface TWPSTFixture : NSObject <PSTCollectionViewDataSource>
@end
@implementation TWPSTFixture
- (NSInteger)collectionView:(PSTCollectionView *)collectionView numberOfItemsInSection:(NSInteger)section {return 80;}
- (PSTCollectionViewCell *)collectionView:(PSTCollectionView *)collectionView cellForItemAtIndexPath:(NSIndexPath *)path {return [collectionView dequeueReusableCellWithReuseIdentifier:@"fixture" forIndexPath:path];}
@end
#endif
@implementation TWAudit
+ (void)run {
    NSMutableArray *checks=[NSMutableArray array];
    void (^check)(NSString *,BOOL)=^(NSString *name,BOOL passed){[checks addObject:@{@"name":name,@"passed":@(passed)}];};
    @try {
        NSString *master=@"#EXTM3U\n#EXT-X-MEDIA:TYPE=VIDEO,GROUP-ID=\"chunked\",NAME=\"1080p60\"\n#EXT-X-STREAM-INF:BANDWIDTH=6000000,RESOLUTION=1920x1080,FRAME-RATE=60,CODECS=\"avc1.64002a,mp4a.40.2\",VIDEO=\"chunked\"\nhigh.m3u8\n#EXT-X-STREAM-INF:BANDWIDTH=900000,RESOLUTION=640x360,FRAME-RATE=30,CODECS=\"avc1.4d401e,mp4a.40.2\",VIDEO=\"360p\"\nlow.m3u8\n#EXT-X-STREAM-INF:BANDWIDTH=128000,CODECS=\"mp4a.40.2\",VIDEO=\"audio_only\"\naudio.m3u8\n";
        NSArray *variants=[TWPlayback variantsFromMaster:master baseURL:[NSURL URLWithString:@"https://example.com/hls/master.m3u8"]];
        TWVariant *source=[variants firstObject];
        check(@"HLS quoted codec list and rendition count",variants.count==3 && [source.codecs isEqualToString:@"avc1.64002a,mp4a.40.2"]);
        check(@"HLS relative rendition URL",[source.url isEqualToString:@"https://example.com/hls/high.m3u8"]);
        check(@"Source rendition is recognized",source.isSource && source.height==1080 && source.frameRate==60);
        TWVariant *audio=[TWPlayback variantFrom:variants forQuality:@"audio"];
        check(@"Audio-only selection",audio.isAudioOnly);
        TWVariant *low=[TWPlayback variantFrom:variants forQuality:@"360"];
        check(@"Manual quality selects correct rendition",low.height==360);
        check(@"Auto keeps adaptive selection",[TWPlayback variantFrom:variants forQuality:@"auto"]==nil);
        check(@"Empty playlist is handled",[TWPlayback variantsFromMaster:@"#EXTM3U\n" baseURL:nil].count==0);
        TWIRCLine *line=[TWIRCLine lineWithString:@"@display-name=Test\\sUser;id=fixture;emotes=25:2-6;badges=moderator/1 :test!test@test.tmi.twitch.tv PRIVMSG #channel :😀 Kappa hello"];
        check(@"IRC tag escapes and channel",[[line.tags objectForKey:@"display-name"] isEqual:@"Test User"] && [line.channel isEqual:@"channel"]);
        TWChatMessage *message=[TWChatMessage messageFromIRCLine:line ownLogin:@"test"];
        check(@"IRC own messages and UTF-16 emote positions",message.isOwn && message.emotes.count==1 && [[message.emotes firstObject] range].location==3);
        TWIRCLine *ping=[TWIRCLine lineWithString:@"PING :tmi.twitch.tv\r\n"];
        check(@"IRC server ping parsing",[ping.command isEqual:@"PING"] && [ping.trailing isEqual:@"tmi.twitch.tv"]);
        NSArray *links=[TWLinks linksInText:@"(https://www.twitch.tv/agraelus), youtu.be/example"];
        check(@"Links strip surrounding punctuation",links.count==2 && [(TWTextLink *)[links firstObject] url] && ![[(TWTextLink *)[links firstObject] url] hasSuffix:@"),"]);
        check(@"OAuth pending response",[TWAuth nextDevicePollIntervalForStatus:400 response:@{@"message":@"authorization_pending"} current:5 networkError:YES]==5);
        check(@"OAuth error-field pending response",[TWAuth nextDevicePollIntervalForStatus:400 response:@{@"error":@"authorization_pending"} current:5 networkError:YES]==5);
        check(@"OAuth slow-down and rate limits",[TWAuth nextDevicePollIntervalForStatus:400 response:@{@"error":@"slow_down"} current:5 networkError:YES]==10 && [TWAuth nextDevicePollIntervalForStatus:429 response:@{} current:10 networkError:YES]==15);
        check(@"OAuth rejection stops polling",[TWAuth nextDevicePollIntervalForStatus:400 response:@{@"error":@"access_denied"} current:5 networkError:YES]==0);
        TWRefreshControl *refresh=[[TWRefreshControl alloc] init];[refresh beginRefreshing];BOOL started=refresh.isRefreshing;[refresh endRefreshing];
        check(@"Refresh control start/stop",started && !refresh.isRefreshing);
        TWRefreshControl *fallback=[TWRefreshControl earlierControl];[fallback beginRefreshing];BOOL fallbackStarted=fallback.isRefreshing;[fallback endRefreshing];
        check(@"iOS 5 refresh fallback start/stop",fallbackStarted && !fallback.isRefreshing);
        TWAttributedLabel *label=[[TWAttributedLabel alloc] initWithFrame:CGRectMake(0,0,300,50)];label.font=[UIFont systemFontOfSize:16];
        [TWLinks styleLabel:label text:@"Open twitch.tv/agraelus" links:[TWLinks linksInText:@"Open twitch.tv/agraelus"] linkColor:[UIColor blueColor]];
        check(@"Link label keeps attributed text",label.attributedText.length==23);
        check(@"Core Text fallback measures text",TWMeasureAttributed(label.attributedText,300).height>0);
        TWGame *game=[[TWGame alloc] init];game.gameId=@"fixture";game.name=@"Fixture";
        TWGridViewController *grid=[[TWGridViewController alloc] initWithKind:TWGridKindGames loader:nil];
        grid.view.frame=CGRectMake(0,0,320,400);[grid replaceItems:@[game,game,game,game]];grid.collectionView.frame=grid.view.bounds;[grid.collectionView layoutIfNeeded];
        check(@"Category grid lays out on a narrow screen",grid.items.count==4 && grid.collectionView.contentSize.height>0);
        grid.view.frame=CGRectMake(0,0,768,600);grid.collectionView.frame=grid.view.bounds;[grid.collectionView.collectionViewLayout invalidateLayout];[grid.collectionView layoutIfNeeded];
        check(@"Category grid reflows on a wide screen",grid.collectionView.bounds.size.width==768 && grid.items.count==4);
#if __IPHONE_OS_VERSION_MIN_REQUIRED < 60000
        TWPSTFixture *fixture=[[TWPSTFixture alloc] init];PSTCollectionViewFlowLayout *layout=[[PSTCollectionViewFlowLayout alloc] init];layout.itemSize=CGSizeMake(50,30);
        PSTCollectionView *legacy=[[PSTCollectionView alloc] initWithFrame:CGRectMake(0,0,320,300) collectionViewLayout:layout];legacy.dataSource=fixture;[legacy registerClass:[PSTCollectionViewCell class] forCellWithReuseIdentifier:@"fixture"];[legacy reloadData];[legacy layoutIfNeeded];
        check(@"iOS 5 collection fallback lays out cells",legacy.contentSize.height>300 && legacy.visibleCells.count>0);
        legacy.contentOffset=CGPointMake(0,200);[legacy layoutIfNeeded];
        check(@"iOS 5 collection fallback scrolls",legacy.contentOffset.y==200 && legacy.visibleCells.count>0);
#endif
        NSDictionary *foundation=TWFoundationCompatibilityTest();for(NSString *key in foundation)check([@"Foundation: " stringByAppendingString:key],[[foundation objectForKey:key] boolValue]);
    } @catch(NSException *exception){check(exception.name,NO);}
    BOOL passed=YES;for(NSDictionary *c in checks)if(![[c objectForKey:@"passed"] boolValue])passed=NO;
    [[TWUtils JSONDataFromObject:@{@"version":[TWUtils appVersion],@"allPassed":@(passed),@"checks":checks,@"loggedIn":@([TWAuth shared].isLoggedIn)}] writeToFile:[NSTemporaryDirectory() stringByAppendingPathComponent:@"twitcher-audit.json"] atomically:YES];
}
+ (void)writePlaybackStatus {
    UIViewController *top=[UIApplication sharedApplication].delegate.window.rootViewController;
    for(;;){if(top.presentedViewController)top=top.presentedViewController;else if([top isKindOfClass:[UINavigationController class]])top=[(UINavigationController *)top topViewController];else if([top isKindOfClass:[UITabBarController class]])top=[(UITabBarController *)top selectedViewController];else break;}
    NSMutableDictionary *report=[NSMutableDictionary dictionaryWithDictionary:@{@"controller":NSStringFromClass(top.class),@"loggedIn":@([TWAuth shared].isLoggedIn),@"version":[TWUtils appVersion]}];
    if([top isKindOfClass:[TWPlayerViewController class]]) {
        AVPlayer *player=[top valueForKey:@"player"];AVPlayerItem *item=[top valueForKey:@"item"];
        NSTimeInterval position=player?CMTimeGetSeconds(player.currentTime):0;
        [report addEntriesFromDictionary:@{@"status":@(item.status),@"rate":@(player.rate),@"position":@(isfinite(position)?position:0),@"errorCode":@(item.error.code),@"variants":[top valueForKey:@"variants"]?@([[top valueForKey:@"variants"] count]):@0}];
        TWIRC *irc=[top valueForKey:@"irc"];[report setObject:@(irc.state) forKey:@"chatState"];
        id chat=[top valueForKey:@"chatView"];[report setObject:@([[chat valueForKey:@"messages"] count]) forKey:@"chatMessages"];
    }
    [[TWUtils JSONDataFromObject:report] writeToFile:[NSTemporaryDirectory() stringByAppendingPathComponent:@"playback-status.json"] atomically:YES];
}
@end
