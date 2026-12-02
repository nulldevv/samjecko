#import "CGAppDelegate.h"
#import "CGRecipesViewController.h"
#import "CGMobsViewController.h"
#import "CGBlocksViewController.h"
#import "CGBrewingViewController.h"
#import "CGIcons.h"

@implementation CGAppDelegate

- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
    self.window = [[UIWindow alloc] initWithFrame:[[UIScreen mainScreen] bounds]];
    
    UIColor *aquaTint = [UIColor colorWithRed:0.20 green:0.46 blue:0.16 alpha:1.0];
    CGRecipesViewController *recipesVC = [[CGRecipesViewController alloc] init];
    UINavigationController *navRecipes = [[UINavigationController alloc] initWithRootViewController:recipesVC];
    navRecipes.navigationBar.tintColor = aquaTint;
    navRecipes.tabBarItem = [[UITabBarItem alloc] initWithTitle:[[NSBundle mainBundle] localizedStringForKey:@"TAB_RECIPES" value:@"" table:nil]
                                                          image:[CGIcons tabCraftingIcon]
                                                            tag:0];
    
    CGMobsViewController *mobsVC = [[CGMobsViewController alloc] init];
    UINavigationController *navMobs = [[UINavigationController alloc] initWithRootViewController:mobsVC];
    navMobs.navigationBar.tintColor = aquaTint;
    navMobs.tabBarItem = [[UITabBarItem alloc] initWithTitle:[[NSBundle mainBundle] localizedStringForKey:@"TAB_MOBS" value:@"" table:nil]
                                                       image:[CGIcons tabMobsIcon]
                                                         tag:1];
    
    CGBlocksViewController *blocksVC = [[CGBlocksViewController alloc] init];
    UINavigationController *navBlocks = [[UINavigationController alloc] initWithRootViewController:blocksVC];
    navBlocks.navigationBar.tintColor = aquaTint;
    navBlocks.tabBarItem = [[UITabBarItem alloc] initWithTitle:[[NSBundle mainBundle] localizedStringForKey:@"TAB_BLOCKS" value:@"" table:nil]
                                                         image:[CGIcons tabBlocksIcon]
                                                           tag:2];
    
    CGBrewingViewController *brewVC = [[CGBrewingViewController alloc] init];
    UINavigationController *navBrew = [[UINavigationController alloc] initWithRootViewController:brewVC];
    navBrew.navigationBar.tintColor = aquaTint;
    navBrew.tabBarItem = [[UITabBarItem alloc] initWithTitle:[[NSBundle mainBundle] localizedStringForKey:@"TAB_BREWING" value:@"" table:nil]
                                                       image:[CGIcons tabBrewingIcon]
                                                         tag:3];
    
    self.tabBarController = [[UITabBarController alloc] init];
    self.tabBarController.viewControllers = @[navRecipes, navMobs, navBlocks, navBrew];
    
    self.window.rootViewController = self.tabBarController;
    [self.window makeKeyAndVisible];
    return YES;
}

@end
