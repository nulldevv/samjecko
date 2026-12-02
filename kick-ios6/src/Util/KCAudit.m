#import "KCAudit.h"
#import "KCCommon.h"
#import "KCPlayback.h"
#import "KCLinks.h"
#import "KCUtils.h"
#import "KCGridViewController.h"
#import "KCStreamCell.h"
#import "KCPlayerViewController.h"
#import <objc/runtime.h>
#import <AVFoundation/AVFoundation.h>
#include <math.h>
#if __IPHONE_OS_VERSION_MIN_REQUIRED < 60000
@interface KCPSTFixture : NSObject <PSTCollectionViewDataSource>
@end
@implementation KCPSTFixture
- (NSInteger)collectionView:(PSTCollectionView *)collectionView numberOfItemsInSection:(NSInteger)section {return 80;}
- (PSTCollectionViewCell *)collectionView:(PSTCollectionView *)collectionView cellForItemAtIndexPath:(NSIndexPath *)path {return [collectionView dequeueReusableCellWithReuseIdentifier:@"fixture" forIndexPath:path];}
@end
#endif
@implementation KCAudit
+ (void)run {
    NSMutableArray *checks=[NSMutableArray array];
    void (^check)(NSString *,BOOL)=^(NSString *name,BOOL passed){[checks addObject:@{@"name":name,@"passed":@(passed)}];};
    @try {
        KCRefreshControl *refresh=[[KCRefreshControl alloc] init];[refresh beginRefreshing];BOOL started=refresh.isRefreshing;[refresh endRefreshing];
        check(@"Refresh control start/stop",started && !refresh.isRefreshing);
        KCRefreshControl *fallback=[KCRefreshControl earlierControl];[fallback beginRefreshing];BOOL fallbackStarted=fallback.isRefreshing;[fallback endRefreshing];
        check(@"iOS 5 refresh fallback start/stop",fallbackStarted && !fallback.isRefreshing);
        UITableViewController *table=[[UITableViewController alloc] initWithStyle:UITableViewStylePlain];table.kcRefreshControl=[[KCRefreshControl alloc] init];[table.kcRefreshControl beginRefreshing];check(@"Table refresh property forwards to UIKit",table.kcRefreshControl.isRefreshing);[table.kcRefreshControl endRefreshing];
        KCAttributedLabel *label=[[KCAttributedLabel alloc] initWithFrame:CGRectMake(0,0,300,50)];label.font=[UIFont systemFontOfSize:16];
        [KCLinks showText:@"Open kick.com/example" inLabel:label linkColor:[UIColor blueColor] lineBreakMode:NSLineBreakByWordWrapping];
        check(@"Link label keeps attributed text",label.attributedText.length==21);
        check(@"Core Text fallback measures text",KCMeasureAttributed(label.attributedText,300).height>0);
        KCCategory *game=[[KCCategory alloc] init];game.name=@"Fixture";
        KCGridViewController *grid=[[KCGridViewController alloc] initWithKind:KCGridKindCategories loader:nil];
        grid.view.frame=CGRectMake(0,0,320,400);[grid replaceItems:@[game,game,game,game]];grid.collectionView.frame=grid.view.bounds;[grid.collectionView layoutIfNeeded];
        check(@"Category grid lays out on a narrow screen",grid.items.count==4 && grid.collectionView.contentSize.height>0);
        grid.view.frame=CGRectMake(0,0,768,600);grid.collectionView.frame=grid.view.bounds;[grid.collectionView.collectionViewLayout invalidateLayout];[grid.collectionView layoutIfNeeded];
        check(@"Category grid reflows on a wide screen",grid.collectionView.bounds.size.width==768 && grid.items.count==4);
#if __IPHONE_OS_VERSION_MIN_REQUIRED < 60000
        KCPSTFixture *fixture=[[KCPSTFixture alloc] init];PSTCollectionViewFlowLayout *layout=[[PSTCollectionViewFlowLayout alloc] init];layout.itemSize=CGSizeMake(50,30);
        PSTCollectionView *legacy=[[PSTCollectionView alloc] initWithFrame:CGRectMake(0,0,320,300) collectionViewLayout:layout];legacy.dataSource=fixture;[legacy registerClass:[PSTCollectionViewCell class] forCellWithReuseIdentifier:@"fixture"];[legacy reloadData];[legacy layoutIfNeeded];
        check(@"iOS 5 collection fallback lays out cells",legacy.contentSize.height>300 && legacy.visibleCells.count>0);
        legacy.contentOffset=CGPointMake(0,200);[legacy layoutIfNeeded];
        check(@"iOS 5 collection fallback scrolls",legacy.contentOffset.y==200 && legacy.visibleCells.count>0);
#endif
        NSDictionary *foundation=KCFoundationCompatibilityTest();for(NSString *key in foundation)check([@"Foundation: " stringByAppendingString:key],[[foundation objectForKey:key] boolValue]);
    } @catch(NSException *exception){check(exception.name,NO);}
    BOOL passed=YES;for(NSDictionary *c in checks)if(![[c objectForKey:@"passed"] boolValue])passed=NO;
    [[KCUtils JSONDataFromObject:@{@"version":[KCUtils appVersion],@"allPassed":@(passed),@"checks":checks}] writeToFile:[NSTemporaryDirectory() stringByAppendingPathComponent:@"kicker-audit.json"] atomically:YES];
}
+ (void)writePlaybackStatus {
    UIViewController *top=[UIApplication sharedApplication].delegate.window.rootViewController;
    for(;;){if(top.presentedViewController)top=top.presentedViewController;else if([top isKindOfClass:[UINavigationController class]])top=[(UINavigationController *)top topViewController];else if([top isKindOfClass:[UITabBarController class]])top=[(UITabBarController *)top selectedViewController];else break;}
    NSMutableDictionary *report=[NSMutableDictionary dictionaryWithDictionary:@{@"controller":NSStringFromClass(top.class),@"version":[KCUtils appVersion]}];
    if([top isKindOfClass:[KCPlayerViewController class]]) {
        AVPlayer *player=[top valueForKey:@"player"];AVPlayerItem *item=player.currentItem;
        NSTimeInterval position=player?CMTimeGetSeconds(player.currentTime):0;
        [report addEntriesFromDictionary:@{@"status":@(item.status),@"rate":@(player.rate),@"position":@(isfinite(position)?position:0),@"errorCode":@(item.error.code),@"variants":[top valueForKey:@"variants"]?@([[top valueForKey:@"variants"] count]):@0}];

    }
    [[KCUtils JSONDataFromObject:report] writeToFile:[NSTemporaryDirectory() stringByAppendingPathComponent:@"playback-status.json"] atomically:YES];
}
@end
