// WPAppDelegate.m - Application delegate for Wasp iOS 6.
#import "WPAppDelegate.h"
#import "WPRootTabBarController.h"
#import "WPClient.h"
#import "WPDiscovery.h"
#import "WPCommon.h"

@implementation WPAppDelegate

- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions
{
    self.window = [[UIWindow alloc] initWithFrame:[[UIScreen mainScreen] bounds]];

    WPRootTabBarController *rootVC = [[WPRootTabBarController alloc] init];
    self.window.rootViewController = rootVC;
    [self.window makeKeyAndVisible];

    // Start auto-discovery on local network
    [[WPDiscovery sharedDiscovery] startDiscovery];

    // Attempt auto-reconnection to the last configured host
    NSString *savedHost = [[NSUserDefaults standardUserDefaults] stringForKey:@"WPPreferredHost"];
    if (savedHost && [savedHost length] > 0) {
        NSInteger port = [[NSUserDefaults standardUserDefaults] integerForKey:@"WPPreferredPort"];
        [[WPClient sharedClient] connectToHost:savedHost port:port > 0 ? port : 3000];
    }

    return YES;
}

- (void)applicationDidBecomeActive:(UIApplication *)application
{
    // If disconnected, try reconnecting
    if ([WPClient sharedClient].connectionState == WPConnectionStateDisconnected) {
        NSString *savedHost = [[NSUserDefaults standardUserDefaults] stringForKey:@"WPPreferredHost"];
        if (savedHost && [savedHost length] > 0) {
            [[WPClient sharedClient] reconnect];
        }
    }
}

- (void)applicationDidEnterBackground:(UIApplication *)application
{
    // Stop discovery while backgrounded to conserve battery
    [[WPDiscovery sharedDiscovery] stopDiscovery];
}

- (void)applicationWillEnterForeground:(UIApplication *)application
{
    [[WPDiscovery sharedDiscovery] startDiscovery];
}

- (BOOL)application:(UIApplication *)application openURL:(NSURL *)url sourceApplication:(NSString *)sourceApplication annotation:(id)annotation
{
    if (!url) return NO;

    NSString *scheme = [[url scheme] lowercaseString];
    if (![scheme isEqualToString:@"wasp"] && ![scheme isEqualToString:@"musicbee"]) {
        return NO;
    }

    NSString *host = [[url host] lowercaseString];
    if ([host isEqualToString:@"play"]) {
        [[WPClient sharedClient] play];
        return YES;
    } else if ([host isEqualToString:@"pause"]) {
        [[WPClient sharedClient] pause];
        return YES;
    } else if ([host isEqualToString:@"playpause"] || [host isEqualToString:@"toggle"]) {
        [[WPClient sharedClient] playPause];
        return YES;
    } else if ([host isEqualToString:@"next"]) {
        [[WPClient sharedClient] next];
        return YES;
    } else if ([host isEqualToString:@"prev"] || [host isEqualToString:@"previous"]) {
        [[WPClient sharedClient] previous];
        return YES;
    }

    return YES;
}

@end
