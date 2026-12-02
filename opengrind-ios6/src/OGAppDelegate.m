#import "OGAppDelegate.h"
#import "OGCommon.h"
#import "TNSettings.h"
#import "TNTLSSocket.h"
#import "OGAuth.h"
#import "OGClient.h"
#import "OGOAuthURLProtocol.h"
#import "OGTheme.h"
#import "OGLoginViewController.h"
#import "OGGridViewController.h"
#import "OGRightNowViewController.h"
#import "OGInboxViewController.h"
#import "OGInterestViewController.h"
#import "OGAlbumsViewController.h"
#import "OGSettingsViewController.h"

@interface OGAppDelegate ()
@property (nonatomic, strong) UITabBarController *tabController;
@end

@implementation OGAppDelegate

- (void)dealloc
{
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions
{
    [TNSettings registerDefaults];
    [TNTLSSocket warmUp];
    [OGTheme applyGlobalAppearance];

    self.window = [[UIWindow alloc] initWithFrame:[[UIScreen mainScreen] bounds]];
    self.window.backgroundColor = [OGTheme obsidianBg];

    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(onAuthDidChange)
                                                 name:OGAuthDidChangeNotification
                                               object:nil];

    [self updateRootControllerAnimated:NO];
    [self.window makeKeyAndVisible];
    return YES;
}

- (void)onAuthDidChange
{
    [self updateRootControllerAnimated:YES];
}

- (UIImage *)tabIconKind:(NSInteger)kind
{
    CGSize sz = CGSizeMake(24, 24);
    UIGraphicsBeginImageContextWithOptions(sz, NO, 0.0f);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    [[UIColor whiteColor] setFill];
    [[UIColor whiteColor] setStroke];
    CGContextSetLineWidth(ctx, 1.8f);

    if (kind == 0) {
        // 3x3 Grid
        for (int r = 0; r < 3; r++) {
            for (int c = 0; c < 3; c++) {
                CGRect rct = CGRectMake(3 + c * 6.5f, 3 + r * 6.5f, 4.8f, 4.8f);
                [[UIBezierPath bezierPathWithRoundedRect:rct cornerRadius:1.0f] fill];
            }
        }
    } else if (kind == 1) {
        // Speech bubble
        UIBezierPath *p = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(3, 4, 18, 13) cornerRadius:4.0f];
        [p stroke];
        [p moveToPoint:CGPointMake(7, 17)];
        [p addLineToPoint:CGPointMake(5, 21)];
        [p addLineToPoint:CGPointMake(12, 17)];
        [p stroke];
    } else if (kind == 2) {
        // Star / Tap
        CGPoint center = CGPointMake(12, 12);
        UIBezierPath *star = [UIBezierPath bezierPath];
        for (int i = 0; i < 10; i++) {
            double ang = -M_PI_2 + i * M_PI / 5.0;
            double rad = (i % 2 == 0) ? 9.5 : 4.2;
            CGPoint pt = CGPointMake(center.x + (CGFloat)(cos(ang) * rad), center.y + (CGFloat)(sin(ang) * rad));
            if (i == 0) [star moveToPoint:pt];
            else [star addLineToPoint:pt];
        }
        [star closePath];
        [star stroke];
    } else if (kind == 3) {
        // Stacked albums
        [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(5, 3, 15, 13) cornerRadius:2.0f] stroke];
        [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(3, 8, 15, 13) cornerRadius:2.0f] stroke];
    } else if (kind == 5) {
        // Right Now lightning bolt
        UIBezierPath *bolt = [UIBezierPath bezierPath];
        [bolt moveToPoint:CGPointMake(14, 2)];
        [bolt addLineToPoint:CGPointMake(6, 13)];
        [bolt addLineToPoint:CGPointMake(12, 13)];
        [bolt addLineToPoint:CGPointMake(10, 22)];
        [bolt addLineToPoint:CGPointMake(18, 11)];
        [bolt addLineToPoint:CGPointMake(12, 11)];
        [bolt closePath];
        [bolt stroke];
    } else {
        // Profile silhouette / Settings
        [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(8, 3, 8, 8)] stroke];
        UIBezierPath *body = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(4, 13, 16, 8) cornerRadius:4.0f];
        [body stroke];
    }

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

- (UINavigationController *)wrapController:(UIViewController *)vc title:(NSString *)title iconKind:(NSInteger)kind
{
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:vc];
    [OGTheme styleNavigationController:nav];
    nav.tabBarItem = [[UITabBarItem alloc] initWithTitle:title image:[self tabIconKind:kind] tag:kind];
    return nav;
}

- (void)updateRootControllerAnimated:(BOOL)animated
{
    if ([[OGAuth shared] isLoggedIn]) {
        OGGridViewController *grid = [[OGGridViewController alloc] init];
        OGRightNowViewController *rightNow = [[OGRightNowViewController alloc] init];
        OGInboxViewController *inbox = [[OGInboxViewController alloc] init];
        OGInterestViewController *interest = [[OGInterestViewController alloc] init];
        OGSettingsViewController *settings = [[OGSettingsViewController alloc] initWithStyle:UITableViewStyleGrouped];

        UITabBarController *tabs = [[UITabBarController alloc] init];
        NSMutableArray *vcs = [NSMutableArray arrayWithObjects:
                               [self wrapController:grid title:L(@"Browse") iconKind:0],
                               [self wrapController:rightNow title:L(@"Right Now") iconKind:5],
                               [self wrapController:inbox title:L(@"Chat") iconKind:1],
                               [self wrapController:interest title:L(@"Taps") iconKind:2],
                               nil];
        if (OGIsPad()) {
            OGAlbumsViewController *albums = [[OGAlbumsViewController alloc] init];
            [vcs addObject:[self wrapController:albums title:L(@"Albums") iconKind:3]];
        }
        [vcs addObject:[self wrapController:settings title:L(@"Profile") iconKind:4]];
        tabs.viewControllers = vcs;
        if ([tabs.tabBar respondsToSelector:@selector(setBarStyle:)]) {
            [tabs.tabBar setValue:@(UIBarStyleBlack) forKey:@"barStyle"];
        }
        self.tabController = tabs;
        self.window.rootViewController = tabs;

        [[OGClient shared] connectWebSocket];
        [[OGClient shared] fetchMyProfileWithCompletion:nil];
    } else {
        [[OGClient shared] disconnectWebSocket];
        self.tabController = nil;
        OGLoginViewController *login = [[OGLoginViewController alloc] init];
        UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:login];
        [OGTheme styleNavigationController:nav];
        self.window.rootViewController = nav;
    }
}

- (void)applicationDidEnterBackground:(UIApplication *)application
{
    [[OGClient shared] disconnectWebSocket];
}

- (void)applicationWillEnterForeground:(UIApplication *)application
{
    if ([[OGAuth shared] isLoggedIn]) {
        [[OGClient shared] connectWebSocket];
    }
}

- (BOOL)application:(UIApplication *)application openURL:(NSURL *)url sourceApplication:(NSString *)sourceApplication annotation:(id)annotation
{
    NSString *tok = [OGOAuthURLProtocol extractAccessTokenFromString:url.absoluteString ?: @""];
    if (tok.length > 0 && ![[OGAuth shared] isLoggedIn]) {
        [[OGAuth shared] loginWithGoogleToken:tok completion:nil];
        return YES;
    }
    return NO;
}

@end
