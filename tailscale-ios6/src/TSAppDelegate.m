#pragma clang diagnostic ignored "-Wunguarded-availability"
#import "TSAppDelegate.h"
#import "TSCommon.h"
#import "TSTheme.h"
#import "TSTLSSocket.h"
#import "TSTabBarController.h"
#import "TSNodesViewController.h"
#import "TSDiagnosticsViewController.h"
#import "TSTunnelManager.h"
#import "TSAccount.h"
#import "TSClient.h"
#include <unistd.h>

@implementation TSAppDelegate

- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions
{
    TSModernSetUp(UIBarStyleBlackOpaque);
    [TSTLSSocket warmUp];

    self.window = [[UIWindow alloc] initWithFrame:[[UIScreen mainScreen] bounds]];
    TSTabBarController *tabBar = [[TSTabBarController alloc] init];
    self.window.rootViewController = tabBar;
    [self.window makeKeyAndVisible];

    return YES;
}

- (void)writeSnapshotToDisk
{
    CGSize size = [UIScreen mainScreen].bounds.size;
    UIGraphicsBeginImageContextWithOptions(size, YES, 1.0);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    for (UIWindow *w in [UIApplication sharedApplication].windows) {
        if (w.hidden || w.alpha <= 0) continue;
        CGContextSaveGState(ctx);
        CGContextTranslateCTM(ctx, w.frame.origin.x, w.frame.origin.y);
        [w.layer renderInContext:ctx];
        CGContextRestoreGState(ctx);
    }
    UIImage *image = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    NSString *path = @"/tmp/ts-ui-snap.png";
    unlink([path UTF8String]);
    [UIImagePNGRepresentation(image) writeToFile:path atomically:NO];
    TSLog(@"Wrote snapshot to %@", path);
}

- (BOOL)application:(UIApplication *)application openURL:(NSURL *)url sourceApplication:(NSString *)sourceApplication annotation:(id)annotation
{
    TSLog(@"Opened with URL: %@", url);
    NSString *action = url.host ?: url.resourceSpecifier;
    if (url.host.length && url.path.length && ![url.path isEqualToString:@"/"]) {
        action = [NSString stringWithFormat:@"%@%@", url.host, url.path];
    }
    while ([action hasPrefix:@"/"]) action = [action substringFromIndex:1];

    TSTabBarController *tabBar = (TSTabBarController *)self.window.rootViewController;
    UINavigationController *nav0 = (UINavigationController *)tabBar.viewControllers.firstObject;
    TSNodesViewController *nodesVC = (TSNodesViewController *)nav0.viewControllers.firstObject;
    UINavigationController *nav1 = (tabBar.viewControllers.count > 1) ? (UINavigationController *)tabBar.viewControllers[1] : nil;
    TSDiagnosticsViewController *diagVC = (TSDiagnosticsViewController *)nav1.viewControllers.firstObject;

    if ([action isEqualToString:@"snapshot"] || [action isEqualToString:@"screen"]) {
        [self writeSnapshotToDisk];
        return YES;
    } else if ([action isEqualToString:@"demo"]) {
        tabBar.selectedIndex = 0;
        [nav0 popToRootViewControllerAnimated:NO];
        [nodesVC activateDemoMode];
        return YES;
    } else if ([action hasPrefix:@"apikey/"]) {
        NSString *key = [action substringFromIndex:7];
        if (key.length > 0) {
            TSAccount *acc = [TSAccount sharedAccount];
            acc.accountType = TSAccountTypeTailscale;
            acc.serverURL = @"https://api.tailscale.com";
            acc.tailnet = @"-";
            acc.apiKey = key;
            [acc save];
            [[TSClient sharedClient] clearCache];
            if (tabBar.presentedViewController) [tabBar dismissViewControllerAnimated:NO completion:nil];
            if (nav0.presentedViewController) [nav0 dismissViewControllerAnimated:NO completion:nil];
            tabBar.selectedIndex = 0;
            [nav0 popToRootViewControllerAnimated:NO];
            [nodesVC refreshNodes];
            [[TSTunnelManager shared] disconnect];
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                [[TSTunnelManager shared] connectWithCompletion:nil];
            });
        }
        return YES;
    } else if ([action isEqualToString:@"connect"]) {
        [[TSTunnelManager shared] connectWithCompletion:^(BOOL success, NSError *error) {
            TSLog(@"URL connect finished: success=%d error=%@", success, error);
        }];
        return YES;
    } else if ([action isEqualToString:@"disconnect"]) {
        [[TSTunnelManager shared] disconnect];
        return YES;
    } else if ([action isEqualToString:@"detail"]) {
        tabBar.selectedIndex = 0;
        [nodesVC pushFirstNodeDetail];
        return YES;
    } else if ([action hasPrefix:@"tab"]) {
        NSInteger idx = [[action substringFromIndex:3] integerValue];
        if (idx >= 0 && idx < (NSInteger)tabBar.viewControllers.count) {
            if (tabBar.presentedViewController) {
                [tabBar dismissViewControllerAnimated:NO completion:nil];
            }
            if (nav0.presentedViewController) {
                [nav0 dismissViewControllerAnimated:NO completion:nil];
            }
            tabBar.selectedIndex = idx;
            UINavigationController *selNav = (UINavigationController *)tabBar.viewControllers[idx];
            [selNav popToRootViewControllerAnimated:NO];
        }
        return YES;
    } else if ([action isEqualToString:@"ping"]) {
        tabBar.selectedIndex = 1;
        [diagVC selectMode:0 andStart:YES];
        return YES;
    } else if ([action isEqualToString:@"ports"]) {
        tabBar.selectedIndex = 1;
        [diagVC selectMode:1 andStart:YES];
        return YES;
    } else if ([action isEqualToString:@"derp"]) {
        tabBar.selectedIndex = 1;
        [diagVC selectMode:2 andStart:YES];
        return YES;
    } else if ([action isEqualToString:@"wg"]) {
        tabBar.selectedIndex = 1;
        [diagVC selectMode:3 andStart:NO];
        return YES;
    } else if ([action isEqualToString:@"dark"]) {
        [[TSTheme shared] setDark:YES];
        return YES;
    } else if ([action isEqualToString:@"light"]) {
        [[TSTheme shared] setDark:NO];
        return YES;
    }

    return YES;
}

- (void)applicationDidBecomeActive:(UIApplication *)application
{
    TSModernRequestNotificationPermission();
}

@end
