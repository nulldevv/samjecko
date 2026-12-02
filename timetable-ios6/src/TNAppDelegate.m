#import <QuartzCore/QuartzCore.h>
#import "TNAppDelegate.h"
#import "TTStopsViewController.h"
#import "TTPlannerViewController.h"
#import "TTAboutViewController.h"
#import "TTResultsViewController.h"
#import "TTItineraryViewController.h"
#import "TTIcons.h"
#import "TNSettings.h"

#import "TNCommon.h"

@implementation TNAppDelegate

static UINavigationController *TTNavigation(UIViewController *root, NSString *title, UIImage *icon)
{
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:root];
    nav.tabBarItem = [[UITabBarItem alloc] initWithTitle:title image:icon tag:0];
    nav.navigationBar.tintColor = [UIColor colorWithRed:0.76 green:0.14 blue:0.17 alpha:1.0];
    return nav;
}

- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions
{
    [TNSettings registerDefaults];

    self.window = [[UIWindow alloc] initWithFrame:[[UIScreen mainScreen] bounds]];
    UITabBarController *tabs = [[UITabBarController alloc] init];
    tabs.viewControllers = @[
        TTNavigation([[TTStopsViewController alloc] init], L(@"Stops"), [TTIcons stopsTabIcon]),
        TTNavigation([[TTPlannerViewController alloc] init], L(@"Journey"), [TTIcons journeyTabIcon]),
        TTNavigation([[TTAboutViewController alloc] init], L(@"About"), [TTIcons aboutTabIcon]),
    ];
    self.window.rootViewController = tabs;
    [self.window makeKeyAndVisible];
    return YES;
}

- (BOOL)application:(UIApplication *)application openURL:(NSURL *)url sourceApplication:(NSString *)sourceApplication annotation:(id)annotation
{
    NSString *s = url.absoluteString ?: @"";
    NSString *lower = [s lowercaseString];
    if (![lower hasPrefix:@"timetable:"]) return NO;

    NSString *target = [s substringFromIndex:@"timetable:".length];
    while ([target hasPrefix:@"/"]) target = [target substringFromIndex:1];

    if ([target isEqualToString:@"snapshot"] || [target isEqualToString:@"screen"]) {
        NSString *path = [NSTemporaryDirectory() stringByAppendingPathComponent:@"screen.png"];
        CGSize size = [UIScreen mainScreen].bounds.size;
        UIGraphicsBeginImageContextWithOptions(size, YES, [UIScreen mainScreen].scale);
        for (UIWindow *w in [UIApplication sharedApplication].windows) {
            if (!w.hidden && w.alpha > 0) [w.layer renderInContext:UIGraphicsGetCurrentContext()];
        }
        UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
        UIGraphicsEndImageContext();
        BOOL ok = [UIImagePNGRepresentation(img) writeToFile:path atomically:YES];
        NSLog(@"[TimeTable] Snapshot: %@", ok ? @"written" : @"failed");
        return YES;
    }

    if ([target isEqualToString:@"pop"]) {
        if ([self.window.rootViewController isKindOfClass:[UITabBarController class]]) {
            UITabBarController *tc = (UITabBarController *)self.window.rootViewController;
            UINavigationController *nav = (UINavigationController *)tc.selectedViewController;
            if ([nav isKindOfClass:[UINavigationController class]]) {
                [nav popViewControllerAnimated:NO];
            }
        }
        return YES;
    }

    if ([target isEqualToString:@"map"]) {
        if ([self.window.rootViewController isKindOfClass:[UITabBarController class]]) {
            UITabBarController *tc = (UITabBarController *)self.window.rootViewController;
            tc.selectedIndex = 0;
            UINavigationController *nav = (UINavigationController *)tc.viewControllers[0];
            if ([nav isKindOfClass:[UINavigationController class]]) {
                UIViewController *root = nav.viewControllers.firstObject;
                if ([root respondsToSelector:@selector(openMap)]) {
                    [root performSelector:@selector(openMap)];
                }
            }
        }
        return YES;
    }

    if ([target hasPrefix:@"plan"]) {
        if ([self.window.rootViewController isKindOfClass:[UITabBarController class]]) {
            UITabBarController *tc = (UITabBarController *)self.window.rootViewController;
            tc.selectedIndex = 1;
            UINavigationController *nav = (UINavigationController *)tc.viewControllers[1];
            if ([nav isKindOfClass:[UINavigationController class]]) {
                TTPlannerViewController *planner = (TTPlannerViewController *)nav.viewControllers.firstObject;
                TTPlace *from = [[TTPlace alloc] init];
                from.name = @"Praha hl.n.";
                from.lat = 50.0831;
                from.lon = 14.4352;
                TTPlace *to = [[TTPlace alloc] init];
                to.name = @"Dejvická";
                to.lat = 50.1011;
                to.lon = 14.3933;
                [planner planFromPlace:from toPlace:to];
            }
        }
        return YES;
    }

    if ([target hasPrefix:@"opentrip"]) {
        if ([self.window.rootViewController isKindOfClass:[UITabBarController class]]) {
            UITabBarController *tc = (UITabBarController *)self.window.rootViewController;
            tc.selectedIndex = 1;
            UINavigationController *nav = (UINavigationController *)tc.viewControllers[1];
            if ([nav isKindOfClass:[UINavigationController class]]) {
                UIViewController *top = nav.topViewController;
                if ([top isKindOfClass:[TTItineraryViewController class]]) {
                    TTItineraryViewController *itin = (TTItineraryViewController *)top;
                    NSIndexPath *ip = [NSIndexPath indexPathForRow:1 inSection:0];
                    [itin.tableView.delegate tableView:itin.tableView didSelectRowAtIndexPath:ip];
                }
            }
        }
        return YES;
    }

    if ([target hasPrefix:@"openitin"]) {
        NSInteger row = 0;
        if ([target rangeOfString:@"1"].location != NSNotFound) row = 1;
        if ([self.window.rootViewController isKindOfClass:[UITabBarController class]]) {
            UITabBarController *tc = (UITabBarController *)self.window.rootViewController;
            tc.selectedIndex = 1;
            UINavigationController *nav = (UINavigationController *)tc.viewControllers[1];
            if ([nav isKindOfClass:[UINavigationController class]]) {
                for (UIViewController *vc in nav.viewControllers) {
                    if ([vc isKindOfClass:[TTResultsViewController class]]) {
                        TTResultsViewController *res = (TTResultsViewController *)vc;
                        if ([res.tableView numberOfRowsInSection:0] > row) {
                            NSIndexPath *ip = [NSIndexPath indexPathForRow:row inSection:0];
                            [nav popToViewController:res animated:NO];
                            [res.tableView.delegate tableView:res.tableView didSelectRowAtIndexPath:ip];
                        }
                        break;
                    }
                }
            }
        }
        return YES;
    }

    if ([target hasPrefix:@"tab"]) {
        // e.g. timetable:tab?index=1 or timetable:tab/1
        NSInteger idx = -1;
        NSRange q = [target rangeOfString:@"index="];
        if (q.location != NSNotFound) {
            idx = [[target substringFromIndex:q.location + q.length] integerValue];
        } else {
            NSArray *parts = [target componentsSeparatedByString:@"/"];
            if (parts.count > 1) idx = [parts[1] integerValue];
        }
        if (idx >= 0 && [self.window.rootViewController isKindOfClass:[UITabBarController class]]) {
            UITabBarController *tc = (UITabBarController *)self.window.rootViewController;
            if (idx < (NSInteger)tc.viewControllers.count) {
                tc.selectedIndex = idx;
                NSLog(@"[TimeTable] Switched tab to %ld", (long)idx);
            }
        }
        return YES;
    }
    return YES;
}

@end
