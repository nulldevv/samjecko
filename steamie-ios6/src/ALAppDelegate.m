#import "ALAppDelegate.h"
#import "ALModern.h"
#import "ALRootViewController.h"
#import "ALSettings.h"
#import "ALTheme.h"
#import "ALUtils.h"
#import "STControllers.h"
#import "STFeatureAudit.h"
#import "STSteam.h"
#import <MediaPlayer/MediaPlayer.h>
#import <QuartzCore/QuartzCore.h>
#include <signal.h>
static UIView *STFindDiagnosticView(UIView *view, Class cls)
{
    if (view.hidden)
        return nil;
    if ([view isKindOfClass:cls])
        return view;
    for (UIView *child in [view.subviews reverseObjectEnumerator])
    {
        UIView *found = STFindDiagnosticView(child, cls);
        if (found)
            return found;
    }
    return nil;
}
static UIView *STDiagnosticView(Class cls)
{
    if ([STDiagnosticChoice() isKindOfClass:cls])
        return STDiagnosticChoice();
    for (UIWindow *window in [[UIApplication sharedApplication].windows reverseObjectEnumerator])
    {
        UIView *v = STFindDiagnosticView(window, cls);
        if (v)
            return v;
    }
    return nil;
}
@implementation ALAppDelegate
- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)options
{
    signal(SIGPIPE, SIG_IGN);
    [ALSettings registerDefaults];
    ALModernSetUp([[ALTheme shared] barStyle]);
    self.window = [[UIWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
    self.rootViewController = [ALRootViewController new];
    self.window.rootViewController = self.rootViewController;
    self.window.backgroundColor = [[ALTheme shared] backgroundColor];
    [self.window makeKeyAndVisible];
    if ([STAccounts all].count > 1)
    {
        UINavigationController *nav = self.rootViewController.viewControllers[3];
        [self.rootViewController selectTab:3];
        [nav pushViewController:[[STAccountsController alloc] initWithStyle:UITableViewStyleGrouped]
                       animated:NO];
    }
    return YES;
}
- (void)applicationDidBecomeActive:(UIApplication *)app
{
    [STServices checkSales];
}
- (void)application:(UIApplication *)app didReceiveLocalNotification:(UILocalNotification *)note
{
    if (app.applicationState == UIApplicationStateActive)
        return;
    STGameListController *c = [[STGameListController alloc] initWithStyle:UITableViewStylePlain];
    c.mode = @"wishlist";
    c.title = STText(@"Wishlist", @"Seznam přání");
    UINavigationController *nav = (id)self.rootViewController.selectedViewController;
    [nav pushViewController:c animated:YES];
}
- (void)applicationDidEnterBackground:(UIApplication *)a
{
    [ALSettings save];
}
- (BOOL)application:(UIApplication *)app
              openURL:(NSURL *)url
    sourceApplication:(NSString *)source
           annotation:(id)annotation
{
    if (![url.scheme isEqualToString:@"steamie"])
        return NO;
    BOOL enabled = [[NSFileManager defaultManager]
        fileExistsAtPath:[[ALUtils appDataPath] stringByAppendingPathComponent:@"diagnostics"]];
    if (!enabled)
        return YES;
    NSString *command = url.host;
    NSDictionary *parameters = [ALUtils parseQuery:url.query];
    if (parameters[@"choice"])
    {
        NSString *choiceURL = [NSString
            stringWithFormat:@"steamie://choose?index=%ld", (long)[parameters[@"choice"] integerValue]];
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 500 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{
            [self application:app
                          openURL:[NSURL URLWithString:choiceURL]
                sourceApplication:source
                       annotation:nil];
        });
    }
    UIViewController *presented = self.rootViewController;
    while (presented.presentedViewController)
        presented = presented.presentedViewController;
    UINavigationController *diagnosticNav = [presented isKindOfClass:[UINavigationController class]]
                                                ? (id)presented
                                                : (id)self.rootViewController.selectedViewController;
    UIViewController *diagnosticTop = diagnosticNav.topViewController;
    if ([command isEqualToString:@"switch"] && ([diagnosticTop isKindOfClass:[STSettingsController class]] ||
                                                [diagnosticTop isKindOfClass:[STFilterController class]]))
    {
        UITableView *table = [(UITableViewController *)diagnosticTop tableView];
        NSInteger row = [parameters[@"row"] integerValue];
        if (row >= 0 && row < [table numberOfRowsInSection:0])
        {
            NSIndexPath *path = [NSIndexPath indexPathForRow:row inSection:0];
            UITableViewCell *cell = [table.dataSource tableView:table cellForRowAtIndexPath:path];
            if ([cell.accessoryView isKindOfClass:[UISwitch class]])
            {
                UISwitch *control = (id)cell.accessoryView;
                control.on = [parameters[@"on"] boolValue];
                [control sendActionsForControlEvents:UIControlEventValueChanged];
            }
        }
        return YES;
    }
    if ([command isEqualToString:@"action"])
    {
        UIBarButtonItem *item = [parameters[@"side"] isEqualToString:@"left"]
                                    ? diagnosticTop.navigationItem.leftBarButtonItem
                                    : diagnosticTop.navigationItem.rightBarButtonItem;
        if (item.enabled && item.target && item.action)
            [[UIApplication sharedApplication] sendAction:item.action to:item.target from:item forEvent:nil];
        return YES;
    }
    if ([command isEqualToString:@"segment"] && [diagnosticTop isKindOfClass:[STGameListController class]])
    {
        UISegmentedControl *segments = [diagnosticTop valueForKey:@"segments"];
        NSInteger index = [parameters[@"index"] integerValue];
        if (index >= 0 && index < segments.numberOfSegments)
        {
            segments.selectedSegmentIndex = index;
            [segments sendActionsForControlEvents:UIControlEventValueChanged];
        }
        return YES;
    }
    if ([command isEqualToString:@"scroll"] && [diagnosticTop isKindOfClass:[UITableViewController class]])
    {
        UITableView *table = [(UITableViewController *)diagnosticTop tableView];
        NSInteger section = [parameters[@"section"] integerValue], row = [parameters[@"row"] integerValue];
        if (section >= 0 && section < [table numberOfSections] && row >= 0 &&
            row < [table numberOfRowsInSection:section])
            [table scrollToRowAtIndexPath:[NSIndexPath indexPathForRow:row inSection:section]
                         atScrollPosition:UITableViewScrollPositionMiddle
                                 animated:NO];
        return YES;
    }
    if ([command isEqualToString:@"choose"])
    {
        NSInteger index = [parameters[@"index"] integerValue];
        UIActionSheet *sheet = (id)STDiagnosticView([UIActionSheet class]);
        UIAlertView *alert = (id)STDiagnosticView([UIAlertView class]);
        if (sheet && index >= 0 && index < sheet.numberOfButtons)
        {
            id<UIActionSheetDelegate> delegate = sheet.delegate;
            [sheet dismissWithClickedButtonIndex:index animated:NO];
            if ([delegate respondsToSelector:@selector(actionSheet:clickedButtonAtIndex:)])
                [delegate actionSheet:sheet clickedButtonAtIndex:index];
        }
        else if (alert && index >= 0 && index < alert.numberOfButtons)
        {
            id<UIAlertViewDelegate> delegate = alert.delegate;
            [alert dismissWithClickedButtonIndex:index animated:NO];
            if ([delegate respondsToSelector:@selector(alertView:clickedButtonAtIndex:)])
                [delegate alertView:alert clickedButtonAtIndex:index];
        }
        return YES;
    }
    if ([command isEqualToString:@"input"])
    {
        UIAlertView *alert = (id)STDiagnosticView([UIAlertView class]);
        if (alert.alertViewStyle == UIAlertViewStylePlainTextInput)
            [alert textFieldAtIndex:0].text = parameters[@"text"] ?: @"";
        else if ([NSStringFromClass(diagnosticTop.class) isEqualToString:@"STComposeController"])
        {
            UITextView *v = [diagnosticTop valueForKey:@"editor"];
            v.text = parameters[@"text"] ?: @"";
        }
        else if ([diagnosticTop isKindOfClass:[STChatController class]])
        {
            UITextField *v = [diagnosticTop valueForKey:@"field"];
            v.text = parameters[@"text"] ?: @"";
        }
        return YES;
    }
    if ([command isEqualToString:@"commit"] &&
        [NSStringFromClass(diagnosticTop.class) isEqualToString:@"STComposeController"])
    {
        [diagnosticTop performSelector:@selector(done)];
        return YES;
    }
    if ([command isEqualToString:@"video-frame"] && [diagnosticTop isKindOfClass:[STVideoController class]])
    {
        MPMoviePlayerViewController *player = [diagnosticTop valueForKey:@"player"];
        UIImage *frame = [player.moviePlayer thumbnailImageAtTime:1
                                                       timeOption:MPMovieTimeOptionNearestKeyFrame];
        [UIImagePNGRepresentation(frame)
            writeToFile:[[ALUtils appDataPath] stringByAppendingPathComponent:@"video-frame.png"]
             atomically:YES];
        return YES;
    }
    if ([command isEqualToString:@"ui-state"])
    {
        NSMutableDictionary *state = [@{
            @"class" : NSStringFromClass(diagnosticTop.class),
            @"dark" : @([ALTheme shared].isDark),
            @"signedIn" : @([STAccounts active] != nil)
        } mutableCopy];
        if ([diagnosticTop respondsToSelector:@selector(screenshots)])
        {
            state[@"screenshots"] = @([[diagnosticTop performSelector:@selector(screenshots)] count]);
            state[@"trailers"] = @([[diagnosticTop performSelector:@selector(trailers)] count]);
            state[@"wished"] = [diagnosticTop valueForKey:@"wished"];
            NSString *appid = STID([diagnosticTop valueForKey:@"game"]);
            BOOL owned = NO;
            for (NSDictionary *game in STNArr([STData cached:[@"library-" stringByAppendingString:STSID()]]))
                if ([STID(game) isEqualToString:appid])
                    owned = YES;
            state[@"owned"] = @(owned);
        }
        if ([diagnosticTop isKindOfClass:[STCartController class]])
            state[@"cartLines"] = @([[diagnosticTop valueForKey:@"lines"] count]);
        if ([diagnosticTop isKindOfClass:[STCollectionsController class]])
            state[@"collections"] = @([STData collections].count);
        if ([diagnosticTop isKindOfClass:[STListController class]])
        {
            state[@"items"] = @([[diagnosticTop valueForKey:@"items"] count]);
            state[@"visibleItems"] = @([[diagnosticTop valueForKey:@"visible"] count]);
        }
        if ([diagnosticTop isKindOfClass:[STSettingsController class]])
        {
            NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
            state[@"lowData"] = @([STData lowData]);
            state[@"loadImages"] =
                @(![defaults objectForKey:@"SteamLoadImages"] || [defaults boolForKey:@"SteamLoadImages"]);
            state[@"saleAlerts"] = @([defaults boolForKey:@"SteamSaleAlerts"]);
        }
        if ([diagnosticTop isKindOfClass:[UITableViewController class]])
        {
            UITableView *t = [(UITableViewController *)diagnosticTop tableView];
            NSMutableArray *rows = [NSMutableArray array];
            for (NSInteger s = 0; s < [t numberOfSections]; s++)
                [rows addObject:@([t numberOfRowsInSection:s])];
            state[@"rows"] = rows;
        }
        if ([diagnosticTop isKindOfClass:[STGameListController class]])
            state[@"games"] = @([[diagnosticTop valueForKey:@"filtered"] count]);
        if ([diagnosticTop isKindOfClass:[STVideoController class]])
        {
            MPMoviePlayerViewController *p = [diagnosticTop valueForKey:@"player"];
            state[@"playbackState"] = @(p.moviePlayer.playbackState);
            state[@"loadState"] = @(p.moviePlayer.loadState);
            state[@"videoDuration"] = @(p.moviePlayer.duration);
            state[@"playbackTime"] = @(p.moviePlayer.currentPlaybackTime);
        }
        [[ALUtils JSONDataFromObject:state]
            writeToFile:[[ALUtils appDataPath] stringByAppendingPathComponent:@"ui-state.json"]
             atomically:YES];
        return YES;
    }
    if ([command isEqualToString:@"feature-audit"])
    {
        STStartFeatureAudit();
        return YES;
    }
    if ([command isEqualToString:@"feature"])
    {
        NSString *name = parameters[@"name"] ?: @"community";
        NSString *appid = parameters[@"appid"] ?: @"620";
        UIViewController *screen = nil;
        if ([name isEqualToString:@"community"])
            screen = [[STMoreController alloc] initWithStyle:UITableViewStyleGrouped];
        if ([name isEqualToString:@"game"])
        {
            STGameController *c = [[STGameController alloc] initWithStyle:UITableViewStyleGrouped];
            c.game = @{@"id" : appid, @"name" : @"Steam"};
            screen = c;
        }
        if ([name isEqualToString:@"reviews"])
        {
            STReviewController *c = [[STReviewController alloc] initWithStyle:UITableViewStylePlain];
            c.appid = appid;
            screen = c;
        }
        if ([name isEqualToString:@"friends"])
            screen = [[STFriendsController alloc] initWithStyle:UITableViewStylePlain];
        if ([name isEqualToString:@"cart"])
            screen = [[STCartController alloc] initWithStyle:UITableViewStyleGrouped];
        if ([name isEqualToString:@"collections"])
            screen = [[STCollectionsController alloc] initWithStyle:UITableViewStyleGrouped];
        if ([name isEqualToString:@"filters"])
            screen = [[STFilterController alloc] initWithStyle:UITableViewStyleGrouped];
        if ([name isEqualToString:@"profile"])
        {
            STProfileScreen *c = [[STProfileScreen alloc] initWithStyle:UITableViewStyleGrouped];
            c.identifier = parameters[@"sid"] ?: STSID();
            screen = c;
        }
        if ([name isEqualToString:@"chat"])
        {
            STChatController *c = [STChatController new];
            c.friendID = STSID();
            screen = c;
        }
        if ([@[ @"wishlist", @"newsHub", @"achievementsHub" ] containsObject:name])
        {
            STGameListController *c = [[STGameListController alloc] initWithStyle:UITableViewStylePlain];
            c.mode = name;
            c.title = name;
            screen = c;
        }
        if ([@[
                @"stats", @"news", @"achievements", @"badges", @"comments", @"groups", @"sessions",
                @"activity"
            ] containsObject:name])
        {
            STListController *c = [[STListController alloc] initWithStyle:UITableViewStyleGrouped];
            c.mode = name;
            c.game = @{@"appid" : appid};
            screen = c;
        }
        UINavigationController *nav = (id)self.rootViewController.selectedViewController;
        if (screen)
            [nav pushViewController:screen animated:NO];
        return YES;
    }
    UINavigationController *activeNavigation = (id)self.rootViewController.selectedViewController;
    UIViewController *activeController = activeNavigation.topViewController;
    if ([command isEqualToString:@"back"])
        [activeNavigation popViewControllerAnimated:NO];
    if ([command isEqualToString:@"close"] && self.rootViewController.presentedViewController)
        [self.rootViewController dismissViewControllerAnimated:NO completion:nil];
    if ([command isEqualToString:@"select"] && [activeController isKindOfClass:[UITableViewController class]])
    {
        UITableViewController *tableController = (id)activeController;
        NSInteger section = [parameters[@"section"] integerValue], row = [parameters[@"row"] integerValue];
        UITableView *table = tableController.tableView;
        if (section >= 0 && section < [table numberOfSections] && row >= 0 &&
            row < [table numberOfRowsInSection:section])
            [table.delegate tableView:table
                didSelectRowAtIndexPath:[NSIndexPath indexPathForRow:row inSection:section]];
    }
    if ([command isEqualToString:@"delete-row"] &&
        ([activeController isKindOfClass:[STCartController class]] ||
         [activeController isKindOfClass:[STCollectionsController class]]))
    {
        UITableView *table = [(UITableViewController *)activeController tableView];
        NSInteger row = [parameters[@"row"] integerValue];
        NSIndexPath *path = [NSIndexPath indexPathForRow:row inSection:0];
        if (row >= 0 && row < [table numberOfRowsInSection:0] &&
            [table.dataSource tableView:table canEditRowAtIndexPath:path])
            [table.dataSource tableView:table
                     commitEditingStyle:UITableViewCellEditingStyleDelete
                      forRowAtIndexPath:path];
    }
    if ([command isEqualToString:@"dark"])
        [[ALTheme shared] setDark:[parameters[@"on"] boolValue]];
    if ([command isEqualToString:@"search"] && [activeController isKindOfClass:[STStoreController class]])
    {
        UISearchBar *search = [activeController valueForKey:@"search"];
        search.text = parameters[@"q"] ?: @"";
        [search.delegate searchBarSearchButtonClicked:search];
    }
    if ([command isEqualToString:@"shot"])
    {
        UIGraphicsBeginImageContextWithOptions(self.window.bounds.size, NO, 0);
        [self.window.layer renderInContext:UIGraphicsGetCurrentContext()];
        NSData *png = UIImagePNGRepresentation(UIGraphicsGetImageFromCurrentImageContext());
        UIGraphicsEndImageContext();
        [png writeToFile:[[ALUtils appDataPath] stringByAppendingPathComponent:@"screen.png"] atomically:YES];
    }
    if ([command isEqualToString:@"tab"])
    {
        NSDictionary *p = [ALUtils parseQuery:url.query];
        [self.rootViewController selectTab:[p[@"n"] integerValue]];
    }
    if ([command isEqualToString:@"login"])
    {
        UINavigationController *nav =
            [[UINavigationController alloc] initWithRootViewController:[STLoginController new]];
        [[ALTheme shared] applyToNavigationBar:nav.navigationBar];
        [self.rootViewController presentViewController:nav animated:NO completion:nil];
    }
    if ([command isEqualToString:@"checks"])
    {
        NSMutableDictionary *report = [NSMutableDictionary dictionaryWithDictionary:@{
            @"tabs" : @(self.rootViewController.viewControllers.count),
            @"version" : [ALUtils appVersion],
            @"signedIn" : @([STAccounts active] != nil)
        }];
        NSString *path = [[ALUtils appDataPath] stringByAppendingPathComponent:@"checks.json"];
        void (^save)(void) = ^{
            [[ALUtils JSONDataFromObject:report] writeToFile:path atomically:YES];
        };
        [STAPI store:nil
            completion:^(id games, NSError *e) {
                report[@"storeGames"] = @([games count]);
                report[@"storeError"] = e.localizedDescription ?: @"";
                save();
            }];
        [STAPI details:@"620"
            completion:^(id raw, NSError *e) {
                NSDictionary *d = STNDict(raw);
                report[@"detailsName"] = STNStr(d[@"name"]) ?: @"";
                report[@"detailsError"] = e.localizedDescription ?: @"";
                save();
            }];
        [STAPI reviews:@"620"
            completion:^(id raw, NSError *e) {
                NSDictionary *d = STNDict(raw);
                report[@"reviewCount"] = @([d[@"reviews"] count]);
                report[@"reviewsError"] = e.localizedDescription ?: @"";
                save();
            }];
        [STAPI auth:@"BeginAuthSessionViaQR"
                fields:@{
                    @"platform_type" : @3,
                    @"device_details" :
                        @{@"device_friendly_name" : @"Steamie for iOS", @"platform_type" : @3},
                    @"website_id" : @"Mobile"
                }
            completion:^(id raw, NSError *e) {
                NSDictionary *d = STNDict(raw);
                report[@"qrLoginAvailable"] =
                    @([d[@"challenge_url"] length] > 0 && [d[@"request_id"] length] > 0);
                report[@"qrError"] = e.localizedDescription ?: @"";
                save();
            }];
        save();
    }
    return YES;
}
@end
