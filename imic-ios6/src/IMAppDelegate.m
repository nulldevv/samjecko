#import "IMAppDelegate.h"
#import "IMMainViewController.h"

@implementation IMAppDelegate

- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
    self.window = [[UIWindow alloc] initWithFrame:[[UIScreen mainScreen] bounds]];
    
    IMMainViewController *mainVC = [[IMMainViewController alloc] init];
    self.navigationController = [[UINavigationController alloc] initWithRootViewController:mainVC];
    self.navigationController.navigationBar.tintColor = [UIColor colorWithRed:0.68 green:0.14 blue:0.16 alpha:1.0];
    
    self.window.rootViewController = self.navigationController;
    [self.window makeKeyAndVisible];
    return YES;
}

@end
