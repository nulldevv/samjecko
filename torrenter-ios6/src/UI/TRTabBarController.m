#import "TRTabBarController.h"
#import "TRTheme.h"
#import "TRCommon.h"
#import "TRTorrentListViewController.h"
#import "TRDownloadsBrowserViewController.h"
#import "TRSettingsViewController.h"
#import <math.h>

static UIImage *TRCreateTorrentsIcon(void)
{
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(30, 30), NO, 0.0);
    [[UIColor whiteColor] setFill];
    [[UIColor whiteColor] setStroke];

    // Downward arrow
    UIBezierPath *arrow = [UIBezierPath bezierPath];
    [arrow moveToPoint:CGPointMake(15, 18)];
    [arrow addLineToPoint:CGPointMake(9, 12)];
    [arrow addLineToPoint:CGPointMake(12, 12)];
    [arrow addLineToPoint:CGPointMake(12, 4)];
    [arrow addLineToPoint:CGPointMake(18, 4)];
    [arrow addLineToPoint:CGPointMake(18, 12)];
    [arrow addLineToPoint:CGPointMake(21, 12)];
    [arrow closePath];
    [arrow fill];

    // Tray
    UIBezierPath *tray = [UIBezierPath bezierPath];
    tray.lineWidth = 2.0;
    [tray moveToPoint:CGPointMake(5, 16)];
    [tray addLineToPoint:CGPointMake(5, 24)];
    [tray addLineToPoint:CGPointMake(25, 24)];
    [tray addLineToPoint:CGPointMake(25, 16)];
    [tray stroke];

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

static UIImage *TRCreateDownloadsIcon(void)
{
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(30, 30), NO, 0.0);
    [[UIColor whiteColor] setStroke];
    [[UIColor whiteColor] setFill];

    // Folder
    UIBezierPath *folder = [UIBezierPath bezierPath];
    folder.lineWidth = 2.0;
    [folder moveToPoint:CGPointMake(3, 8)];
    [folder addLineToPoint:CGPointMake(11, 8)];
    [folder addLineToPoint:CGPointMake(13, 11)];
    [folder addLineToPoint:CGPointMake(27, 11)];
    [folder addLineToPoint:CGPointMake(27, 24)];
    [folder addLineToPoint:CGPointMake(3, 24)];
    [folder closePath];
    [folder stroke];

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

static UIImage *TRCreateSettingsIcon(void)
{
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(30, 30), NO, 0.0);
    [[UIColor whiteColor] setFill];

    CGFloat cx = 15, cy = 15;
    CGFloat outerR = 11, innerR = 8.5;
    UIBezierPath *gear = [UIBezierPath bezierPath];
    int teeth = 6;
    for (int i = 0; i < teeth; i++) {
        CGFloat a1 = i * (2 * M_PI / teeth);
        CGFloat a2 = a1 + (M_PI / (teeth * 2));
        CGFloat a3 = a1 + (2 * M_PI / teeth);

        CGPoint p1 = CGPointMake(cx + outerR * cos(a1), cy + outerR * sin(a1));
        CGPoint p2 = CGPointMake(cx + outerR * cos(a2), cy + outerR * sin(a2));
        CGPoint p3 = CGPointMake(cx + innerR * cos(a2), cy + innerR * sin(a2));
        CGPoint p4 = CGPointMake(cx + innerR * cos(a3), cy + innerR * sin(a3));

        if (i == 0) [gear moveToPoint:p1];
        else [gear addLineToPoint:p1];
        [gear addLineToPoint:p2];
        [gear addLineToPoint:p3];
        [gear addLineToPoint:p4];
    }
    [gear closePath];
    [gear fill];

    // Center hole
    UIBezierPath *hole = [UIBezierPath bezierPathWithOvalInRect:CGRectMake(cx - 3.5, cy - 3.5, 7, 7)];
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    CGContextSetBlendMode(ctx, kCGBlendModeClear);
    [[UIColor clearColor] setFill];
    [hole fill];

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

@implementation TRTabBarController

- (void)viewDidLoad
{
    [super viewDidLoad];

    TRTorrentListViewController *torrentsVC = [[TRTorrentListViewController alloc] init];
    UINavigationController *navTorrents = [[UINavigationController alloc] initWithRootViewController:torrentsVC];
    navTorrents.tabBarItem = [[UITabBarItem alloc] initWithTitle:L(@"Torrents") image:TRCreateTorrentsIcon() tag:0];

    TRDownloadsBrowserViewController *downloadsVC = [[TRDownloadsBrowserViewController alloc] init];
    UINavigationController *navDownloads = [[UINavigationController alloc] initWithRootViewController:downloadsVC];
    navDownloads.tabBarItem = [[UITabBarItem alloc] initWithTitle:L(@"Downloads") image:TRCreateDownloadsIcon() tag:1];

    TRSettingsViewController *settingsVC = [[TRSettingsViewController alloc] init];
    UINavigationController *navSettings = [[UINavigationController alloc] initWithRootViewController:settingsVC];
    navSettings.tabBarItem = [[UITabBarItem alloc] initWithTitle:L(@"Settings") image:TRCreateSettingsIcon() tag:2];

    self.viewControllers = @[navTorrents, navDownloads, navSettings];

    [self applyTheme];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(applyTheme) name:TRThemeDidChangeNotification object:nil];
}

- (void)dealloc
{
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)applyTheme
{
    TRTheme *th = [TRTheme shared];
    TRModernStyleTabBar(self.tabBar);

    for (UINavigationController *nav in self.viewControllers) {
        nav.navigationBar.barStyle = th.isDark ? UIBarStyleBlack : UIBarStyleDefault;
        if ([nav.navigationBar respondsToSelector:@selector(setBackgroundImage:forBarMetrics:)]) {
            [nav.navigationBar setBackgroundImage:[th navigationBarBackgroundImage] forBarMetrics:UIBarMetricsDefault];
        }
    }
}

@end
