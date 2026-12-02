#import "RDAppDelegate.h"
#import "RDSubredditsViewController.h"
#import "RDFeedViewController.h"
#import "RDAccountViewController.h"
#import "RDPost.h"
#import "RDIcons.h"
#import "NKNet.h"

@interface RDAppDelegate ()
@property (nonatomic, strong) UITabBarController *tabBarController;
@end

@implementation RDAppDelegate

- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
    NKSelfTestIfRequested(@"Redditor", ^(void (^log)(NSString *line)) {
        __block RDPost *samplePost = nil;
        dispatch_semaphore_t sem = dispatch_semaphore_create(0);
        [[RDFeedStore sharedStore] fetchPostsForSubreddit:@"LegacyJailbreak" sort:@"hot" completion:^(NSArray *posts, NSError *error) {
            samplePost = posts.firstObject;
            log([NSString stringWithFormat:@"Feed r/LegacyJailbreak: count=%lu first='%@' err=%@",
                 (unsigned long)posts.count, samplePost.title, error]);
            dispatch_semaphore_signal(sem);
        }];
        dispatch_semaphore_wait(sem, dispatch_time(DISPATCH_TIME_NOW, (int64_t)(15 * NSEC_PER_SEC)));

        dispatch_semaphore_t semSearch = dispatch_semaphore_create(0);
        [[RDFeedStore sharedStore] searchPostsWithQuery:@"iphone" inSubreddit:@"LegacyJailbreak" completion:^(NSArray *posts, NSError *error) {
            RDPost *first = posts.firstObject;
            log([NSString stringWithFormat:@"Post Search 'iphone' in r/LegacyJailbreak: count=%lu first='%@' err=%@",
                 (unsigned long)posts.count, first.title, error]);
            dispatch_semaphore_signal(semSearch);
        }];
        dispatch_semaphore_wait(semSearch, dispatch_time(DISPATCH_TIME_NOW, (int64_t)(15 * NSEC_PER_SEC)));
    });

    self.window = [[UIWindow alloc] initWithFrame:[[UIScreen mainScreen] bounds]];

    UIColor *redditOrange = [UIColor colorWithRed:0.86 green:0.24 blue:0.08 alpha:1.0];

    // Tab 1: Subreddits
    RDSubredditsViewController *subVC = [[RDSubredditsViewController alloc] init];
    UINavigationController *navSub = [[UINavigationController alloc] initWithRootViewController:subVC];
    navSub.tabBarItem = [[UITabBarItem alloc] initWithTitle:NSLocalizedString(@"TAB_SUBREDDITS", nil) image:[RDIcons tabListIcon] tag:0];
    navSub.navigationBar.tintColor = redditOrange;

    // Tab 2: Popular Feed
    RDFeedViewController *popVC = [[RDFeedViewController alloc] init];
    popVC.subreddit = @"popular";
    UINavigationController *navPop = [[UINavigationController alloc] initWithRootViewController:popVC];
    navPop.tabBarItem = [[UITabBarItem alloc] initWithTitle:NSLocalizedString(@"TAB_FEED", nil) image:[RDIcons tabFeedIcon] tag:1];
    navPop.navigationBar.tintColor = redditOrange;

    // Tab 3: Account & Profile
    RDAccountViewController *accVC = [[RDAccountViewController alloc] init];
    UINavigationController *navAcc = [[UINavigationController alloc] initWithRootViewController:accVC];
    navAcc.tabBarItem = [[UITabBarItem alloc] initWithTitle:NSLocalizedString(@"TAB_ACCOUNT", nil) image:[RDIcons tabAccountIcon] tag:2];
    navAcc.navigationBar.tintColor = redditOrange;

    self.tabBarController = [[UITabBarController alloc] init];
    self.tabBarController.viewControllers = @[navSub, navPop, navAcc];
    self.tabBarController.selectedIndex = 1;

    self.window.rootViewController = self.tabBarController;
    [self.window makeKeyAndVisible];
    return YES;
}

@end
