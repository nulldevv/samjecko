#import "TVAppDelegate.h"
#import "TVMainViewController.h"
#import "TVClient.h"
#import "NKNet.h"

@implementation TVAppDelegate

- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
    NKSelfTestIfRequested(@"ATVRemote", ^(void (^log)(NSString *line)) {
        TVClient *c = [TVClient sharedClient];
        BOOL ok = [c executeAdbShellCommand:@"input keyevent 0" onHost:@"192.168.1.100" port:5555];
        log([NSString stringWithFormat:@"Android TV ADB (192.168.1.100:5555): host=%@ proto=%@ adbOk=%d", c.host, c.protocol, ok]);
    });

    self.window = [[UIWindow alloc] initWithFrame:[[UIScreen mainScreen] bounds]];
    
    TVMainViewController *mainVC = [[TVMainViewController alloc] init];
    self.navigationController = [[UINavigationController alloc] initWithRootViewController:mainVC];
    self.navigationController.navigationBar.tintColor = [UIColor colorWithRed:0.18 green:0.20 blue:0.23 alpha:1.0];
    
    self.window.rootViewController = self.navigationController;
    [self.window makeKeyAndVisible];
    return YES;
}

@end
