// WPRootTabBarController.m - Main tab bar container with skeuomorphic iOS 6 chrome.
#import "WPRootTabBarController.h"
#import "WPNowPlayingViewController.h"
#import "WPQueueViewController.h"
#import "WPPlaylistsViewController.h"
#import "WPSettingsViewController.h"
#import "WPTheme.h"
#import "WPCommon.h"

@implementation WPRootTabBarController

- (void)viewDidLoad
{
    [super viewDidLoad];

    // Navigation bar appearance
    UINavigationBar *nbAppearance = [UINavigationBar appearance];
    [nbAppearance setBackgroundImage:[WPTheme navigationBarBackgroundImage] forBarMetrics:UIBarMetricsDefault];
    [nbAppearance setTitleTextAttributes:@{
        UITextAttributeTextColor: [WPTheme textPrimaryColor],
        UITextAttributeTextShadowColor: [UIColor blackColor],
        UITextAttributeTextShadowOffset: [NSValue valueWithCGSize:CGSizeMake(0, 1)],
        UITextAttributeFont: [UIFont boldSystemFontOfSize:19.0]
    }];

    // Tab bar appearance
    UITabBar *tbAppearance = [UITabBar appearance];
    [tbAppearance setBackgroundImage:[WPTheme tabBarBackgroundImage]];
    [tbAppearance setSelectedImageTintColor:[WPTheme amberColor]];

    // 1. Now Playing
    WPNowPlayingViewController *npVC = [[WPNowPlayingViewController alloc] init];
    UINavigationController *npNav = [[UINavigationController alloc] initWithRootViewController:npVC];
    npNav.tabBarItem = [[UITabBarItem alloc] initWithTitle:L(@"Now Playing")
                                                     image:[self createTabIconForType:0]
                                                       tag:0];

    // 2. Queue
    WPQueueViewController *queueVC = [[WPQueueViewController alloc] init];
    UINavigationController *queueNav = [[UINavigationController alloc] initWithRootViewController:queueVC];
    queueNav.tabBarItem = [[UITabBarItem alloc] initWithTitle:L(@"Queue")
                                                        image:[self createTabIconForType:1]
                                                          tag:1];

    // 3. Playlists
    WPPlaylistsViewController *plVC = [[WPPlaylistsViewController alloc] init];
    UINavigationController *plNav = [[UINavigationController alloc] initWithRootViewController:plVC];
    plNav.tabBarItem = [[UITabBarItem alloc] initWithTitle:L(@"Playlists")
                                                     image:[self createTabIconForType:2]
                                                       tag:2];

    // 4. Settings
    WPSettingsViewController *setVC = [[WPSettingsViewController alloc] init];
    UINavigationController *setNav = [[UINavigationController alloc] initWithRootViewController:setVC];
    setNav.tabBarItem = [[UITabBarItem alloc] initWithTitle:L(@"Settings")
                                                      image:[self createTabIconForType:3]
                                                        tag:3];

    self.viewControllers = @[npNav, queueNav, plNav, setNav];
}

- (UIImage *)createTabIconForType:(NSInteger)type
{
    CGFloat s = 30.0;
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(s, s), NO, 0.0);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    CGContextSetRGBFillColor(ctx, 1.0, 1.0, 1.0, 1.0);
    CGContextSetRGBStrokeColor(ctx, 1.0, 1.0, 1.0, 1.0);

    if (type == 0) {
        // Musical note / vinyl disc
        CGContextSetLineWidth(ctx, 2.0);
        CGContextStrokeEllipseInRect(ctx, CGRectMake(3, 3, 24, 24));
        CGContextFillEllipseInRect(ctx, CGRectMake(12, 12, 6, 6));
    } else if (type == 1) {
        // Queue lines
        CGContextFillRect(ctx, CGRectMake(5, 7, 20, 2.5));
        CGContextFillRect(ctx, CGRectMake(5, 14, 20, 2.5));
        CGContextFillRect(ctx, CGRectMake(5, 21, 20, 2.5));
    } else if (type == 2) {
        // Playlists (list with small note)
        CGContextFillRect(ctx, CGRectMake(4, 8, 14, 2.5));
        CGContextFillRect(ctx, CGRectMake(4, 15, 14, 2.5));
        CGContextFillRect(ctx, CGRectMake(4, 22, 14, 2.5));
        // Note
        CGContextFillEllipseInRect(ctx, CGRectMake(20, 18, 6, 5));
        CGContextFillRect(ctx, CGRectMake(24, 8, 2, 12));
    } else {
        // Settings Gear
        CGPoint center = CGPointMake(15, 15);
        CGFloat r = 9.0;
        CGContextSetLineWidth(ctx, 2.5);
        CGContextStrokeEllipseInRect(ctx, CGRectMake(center.x - r, center.y - r, r * 2, r * 2));
        for (int i = 0; i < 6; i++) {
            CGFloat a = i * (M_PI / 3.0);
            CGFloat x1 = center.x + (r - 1) * cosf(a);
            CGFloat y1 = center.y + (r - 1) * sinf(a);
            CGFloat x2 = center.x + (r + 4) * cosf(a);
            CGFloat y2 = center.y + (r + 4) * sinf(a);
            CGContextMoveToPoint(ctx, x1, y1);
            CGContextAddLineToPoint(ctx, x2, y2);
            CGContextStrokePath(ctx);
        }
    }

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

@end
