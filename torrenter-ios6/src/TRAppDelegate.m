#import "TRAppDelegate.h"
#import "TRCommon.h"
#import "TRModern.h"
#import "TRTheme.h"
#import "TRTabBarController.h"
#import "TRTorrentManager.h"
#import "TRTLSSocket.h"

@implementation TRAppDelegate

- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions
{
    TRModernSetUp(UIBarStyleDefault);
    [TRTLSSocket warmUp];

    [[TRTorrentManager sharedManager] start];

    self.window = [[UIWindow alloc] initWithFrame:[[UIScreen mainScreen] bounds]];
    self.window.rootViewController = [[TRTabBarController alloc] init];
    [self.window makeKeyAndVisible];

    // Handle URL opened at launch
    NSURL *url = [launchOptions objectForKey:UIApplicationLaunchOptionsURLKey];
    if (url) {
        [self handleIncomingURL:url];
    }

    return YES;
}

- (BOOL)application:(UIApplication *)application openURL:(NSURL *)url sourceApplication:(NSString *)sourceApplication annotation:(id)annotation
{
    return [self handleIncomingURL:url];
}

- (BOOL)handleIncomingURL:(NSURL *)url
{
    if (!url) return NO;

    if ([url.scheme.lowercaseString isEqualToString:@"magnet"]) {
        NSString *magnetURI = url.absoluteString;
        NSError *err = nil;
        TRTorrent *t = [[TRTorrentManager sharedManager] addTorrentWithMagnetURI:magnetURI savePath:nil error:&err];
        if (t) {
            [[TRTorrentManager sharedManager] startTorrent:t];
            return YES;
        }
    } else if (url.isFileURL && [[url.pathExtension lowercaseString] isEqualToString:@"torrent"]) {
        NSData *data = [NSData dataWithContentsOfURL:url];
        if (data.length) {
            NSError *err = nil;
            TRTorrent *t = [[TRTorrentManager sharedManager] addTorrentWithData:data savePath:nil error:&err];
            if (t) {
                [[TRTorrentManager sharedManager] startTorrent:t];
                return YES;
            }
        }
    }
    return NO;
}

- (void)applicationDidEnterBackground:(UIApplication *)application
{
    [[TRTorrentManager sharedManager] saveState];
}

- (void)applicationWillTerminate:(UIApplication *)application
{
    [[TRTorrentManager sharedManager] stop];
}

@end
