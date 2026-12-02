#import "PCAppDelegate.h"
#import <QuartzCore/QuartzCore.h>
#import "PCCommon.h"
#import "PCModern.h"
#import "PCTheme.h"
#import "PCSettings.h"
#import "PCCaptureStore.h"
#import "PCCaptureServer.h"
#import "PCTLSSocket.h"
#import "PCFeedViewController.h"
#import "PCRequestDetailViewController.h"
#import "PCAppsViewController.h"
#import "PCComposerViewController.h"
#import "PCSettingsViewController.h"

@interface PCAppDelegate ()
@property (nonatomic) UIBackgroundTaskIdentifier bgTask;
@end

@implementation PCAppDelegate

- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions
{
    _bgTask = UIBackgroundTaskInvalid;
    PCModernSetUp(UIBarStyleDefault);

    [PCTLSSocket warmUp];
    [[PCSettings sharedSettings] save];
    [[PCCaptureStore sharedStore] loadFromDisk];
    [[PCCaptureStore sharedStore] ingestSpoolFile];
    if ([[PCCaptureStore sharedStore] allRecords].count == 0 &&
        ![[NSUserDefaults standardUserDefaults] boolForKey:@"PCAPiOS_SeededSample101"]) {
        [[PCCaptureStore sharedStore] loadSampleTraffic];
        [[NSUserDefaults standardUserDefaults] setBool:YES forKey:@"PCAPiOS_SeededSample101"];
        [[NSUserDefaults standardUserDefaults] synchronize];
    }
    [[PCCaptureServer sharedServer] syncWithSettings];

    self.window = [[UIWindow alloc] initWithFrame:[[UIScreen mainScreen] bounds]];

    PCFeedViewController *feedVC = [[PCFeedViewController alloc] init];
    UINavigationController *feedNav = [[UINavigationController alloc] initWithRootViewController:feedVC];
    [PCTheme applyNavigationTheme:feedNav.navigationBar];

    PCAppsViewController *appsVC = [[PCAppsViewController alloc] init];
    UINavigationController *appsNav = [[UINavigationController alloc] initWithRootViewController:appsVC];
    [PCTheme applyNavigationTheme:appsNav.navigationBar];

    PCComposerViewController *compVC = [[PCComposerViewController alloc] init];
    UINavigationController *compNav = [[UINavigationController alloc] initWithRootViewController:compVC];
    [PCTheme applyNavigationTheme:compNav.navigationBar];

    PCSettingsViewController *setVC = [[PCSettingsViewController alloc] init];
    UINavigationController *setNav = [[UINavigationController alloc] initWithRootViewController:setVC];
    [PCTheme applyNavigationTheme:setNav.navigationBar];

    self.tabBarController = [[UITabBarController alloc] init];
    self.tabBarController.viewControllers = [NSArray arrayWithObjects:feedNav, appsNav, compNav, setNav, nil];

    self.window.rootViewController = self.tabBarController;
    [self.window makeKeyAndVisible];
    return YES;
}

- (void)writeWindowSnapshotToPath:(NSString *)outPath
{
    if (!self.window || outPath.length == 0) return;
    UIGraphicsBeginImageContextWithOptions(self.window.bounds.size, NO, [UIScreen mainScreen].scale);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    if (ctx) {
        for (UIWindow *win in [[UIApplication sharedApplication] windows]) {
            if (!win.hidden && win.alpha > 0.01f) {
                CGContextSaveGState(ctx);
                CGContextTranslateCTM(ctx, win.frame.origin.x, win.frame.origin.y);
                [win.layer renderInContext:ctx];
                CGContextRestoreGState(ctx);
            }
        }
    }
    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    if (img) {
        NSData *png = UIImagePNGRepresentation(img);
        [png writeToFile:outPath atomically:YES];
    }
}

- (BOOL)application:(UIApplication *)application
            openURL:(NSURL *)url
  sourceApplication:(NSString *)sourceApplication
         annotation:(id)annotation
{
    if (!url) return NO;
    NSString *host = [[url host] lowercaseString];
    if ([host isEqualToString:@"qa-probe"] &&
        [[NSFileManager defaultManager] fileExistsAtPath:[[NSHomeDirectory() stringByAppendingPathComponent:@"Documents"] stringByAppendingPathComponent:@"debug"]]) {
        [[PCCaptureStore sharedStore] ingestSpoolFile];
        BOOL seen = NO;
        for (PCRequestRecord *record in [[PCCaptureStore sharedStore] allRecords]) {
            if ([record.url hasSuffix:@"/codex-pcap-probe-103"]) { seen = YES; break; }
        }
        NSDictionary *result = @{ @"probeVisible": @(seen), @"sharedSpool": @([PCSpoolDirectory() isEqualToString:@"/var/tmp/pcapios"]) };
        [result writeToFile:[NSTemporaryDirectory() stringByAppendingPathComponent:@"pcap-qa.plist"] atomically:YES];
        return YES;
    }
    if ([host isEqualToString:@"snapshot"]) {
        NSString *dir = PCSpoolDirectory();
        NSString *file = [dir stringByAppendingPathComponent:@"screen.png"];
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.35 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            [self writeWindowSnapshotToPath:file];
        });
        return YES;
    }
    if ([host isEqualToString:@"walkthrough"]) {
        NSString *dir = PCSpoolDirectory();
        if ([[PCCaptureStore sharedStore] allRecords].count < 3) {
            [[PCCaptureStore sharedStore] loadSampleTraffic];
        }
        self.tabBarController.selectedIndex = 0;
        UINavigationController *feedNav = (UINavigationController *)[self.tabBarController.viewControllers objectAtIndex:0];
        [feedNav popToRootViewControllerAnimated:NO];

        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.4 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            [self writeWindowSnapshotToPath:[dir stringByAppendingPathComponent:@"shot-1-traffic.png"]];

            NSArray *recs = [[PCCaptureStore sharedStore] allRecords];
            if (recs.count > 0) {
                PCRequestRecord *target = [recs objectAtIndex:0];
                for (PCRequestRecord *cand in recs) {
                    if ([cand.method isEqualToString:@"POST"] && [cand parsedBodyArguments].count > 0) {
                        target = cand;
                        break;
                    }
                }
                PCRequestDetailViewController *det = [[PCRequestDetailViewController alloc] initWithRecord:target];
                [feedNav pushViewController:det animated:NO];
            }
        });

        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.9 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            [self writeWindowSnapshotToPath:[dir stringByAppendingPathComponent:@"shot-2-detail.png"]];
            [feedNav popToRootViewControllerAnimated:NO];
            self.tabBarController.selectedIndex = 1;
        });

        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.4 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            [self writeWindowSnapshotToPath:[dir stringByAppendingPathComponent:@"shot-3-apps.png"]];
            self.tabBarController.selectedIndex = 2;
        });

        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.9 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            [self writeWindowSnapshotToPath:[dir stringByAppendingPathComponent:@"shot-4-composer.png"]];
            self.tabBarController.selectedIndex = 3;
        });

        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.4 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            [self writeWindowSnapshotToPath:[dir stringByAppendingPathComponent:@"shot-5-settings.png"]];
            self.tabBarController.selectedIndex = 0;
        });
        return YES;
    }
    return NO;
}

- (void)applicationDidEnterBackground:(UIApplication *)application
{
    [[PCCaptureStore sharedStore] saveToDisk];
    if ([PCSettings sharedSettings].captureEnabled && [PCSettings sharedSettings].backgroundKeepAlive) {
        if (_bgTask == UIBackgroundTaskInvalid) {
            _bgTask = [application beginBackgroundTaskWithExpirationHandler:^{
                if (_bgTask != UIBackgroundTaskInvalid) {
                    [application endBackgroundTask:_bgTask];
                    _bgTask = UIBackgroundTaskInvalid;
                }
            }];
        }
    }
}

- (void)applicationWillEnterForeground:(UIApplication *)application
{
    if (_bgTask != UIBackgroundTaskInvalid) {
        [application endBackgroundTask:_bgTask];
        _bgTask = UIBackgroundTaskInvalid;
    }
    [[PCCaptureStore sharedStore] ingestSpoolFile];
}

- (void)applicationWillTerminate:(UIApplication *)application
{
    [[PCCaptureStore sharedStore] saveToDisk];
}

@end
