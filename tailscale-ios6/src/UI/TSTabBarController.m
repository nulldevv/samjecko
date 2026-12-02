#pragma clang diagnostic ignored "-Wunguarded-availability"
#import "TSTabBarController.h"
#import "TSTheme.h"
#import "TSCommon.h"
#import "TSNodesViewController.h"
#import "TSDiagnosticsViewController.h"
#import "TSExitNodesViewController.h"
#import "TSTaildropViewController.h"
#import "TSSettingsViewController.h"
#import <math.h>

static UIImage *TSCreateMachinesIcon(void)
{
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(30, 30), NO, 0.0);
    [[UIColor whiteColor] setFill];
    [[UIColor whiteColor] setStroke];

    UIBezierPath *screen = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(2, 4, 26, 17) cornerRadius:2.5];
    screen.lineWidth = 2.0;
    [screen stroke];

    UIBezierPath *line1 = [UIBezierPath bezierPathWithRect:CGRectMake(6, 8, 18, 2)];
    [line1 fill];
    UIBezierPath *line2 = [UIBezierPath bezierPathWithRect:CGRectMake(6, 13, 18, 2)];
    [line2 fill];

    UIBezierPath *stem = [UIBezierPath bezierPathWithRect:CGRectMake(13.5, 21, 3, 4)];
    [stem fill];

    UIBezierPath *base = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(8, 24, 14, 2.5) cornerRadius:1.0];
    [base fill];

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

static UIImage *TSCreateDiagnosticsIcon(void)
{
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(30, 30), NO, 0.0);
    [[UIColor whiteColor] setStroke];

    UIBezierPath *pulse = [UIBezierPath bezierPath];
    pulse.lineWidth = 2.2;
    pulse.lineCapStyle = kCGLineCapRound;
    pulse.lineJoinStyle = kCGLineJoinRound;

    [pulse moveToPoint:CGPointMake(2, 15)];
    [pulse addLineToPoint:CGPointMake(8, 15)];
    [pulse addLineToPoint:CGPointMake(11, 6)];
    [pulse addLineToPoint:CGPointMake(15, 24)];
    [pulse addLineToPoint:CGPointMake(19, 10)];
    [pulse addLineToPoint:CGPointMake(22, 17)];
    [pulse addLineToPoint:CGPointMake(24, 15)];
    [pulse addLineToPoint:CGPointMake(28, 15)];
    [pulse stroke];

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

static UIImage *TSCreateExitNodesIcon(void)
{
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(30, 30), NO, 0.0);
    [[UIColor whiteColor] setStroke];

    UIBezierPath *circle = [UIBezierPath bezierPathWithOvalInRect:CGRectMake(3, 3, 24, 24)];
    circle.lineWidth = 2.0;
    [circle stroke];

    UIBezierPath *eq = [UIBezierPath bezierPath];
    eq.lineWidth = 1.6;
    [eq moveToPoint:CGPointMake(3, 15)];
    [eq addLineToPoint:CGPointMake(27, 15)];
    [eq stroke];

    UIBezierPath *meridian = [UIBezierPath bezierPathWithOvalInRect:CGRectMake(9, 3, 12, 24)];
    meridian.lineWidth = 1.6;
    [meridian stroke];

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

static UIImage *TSCreateTaildropIcon(void)
{
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(30, 30), NO, 0.0);
    [[UIColor whiteColor] setStroke];
    [[UIColor whiteColor] setFill];

    UIBezierPath *arrow = [UIBezierPath bezierPath];
    arrow.lineWidth = 2.4;
    arrow.lineCapStyle = kCGLineCapRound;
    arrow.lineJoinStyle = kCGLineJoinRound;
    [arrow moveToPoint:CGPointMake(15, 3)];
    [arrow addLineToPoint:CGPointMake(15, 17)];
    [arrow stroke];

    UIBezierPath *head = [UIBezierPath bezierPath];
    head.lineWidth = 2.4;
    head.lineCapStyle = kCGLineCapRound;
    head.lineJoinStyle = kCGLineJoinRound;
    [head moveToPoint:CGPointMake(10, 12)];
    [head addLineToPoint:CGPointMake(15, 17)];
    [head addLineToPoint:CGPointMake(20, 12)];
    [head stroke];

    UIBezierPath *tray = [UIBezierPath bezierPath];
    tray.lineWidth = 2.0;
    tray.lineCapStyle = kCGLineCapSquare;
    tray.lineJoinStyle = kCGLineJoinMiter;
    [tray moveToPoint:CGPointMake(4, 15)];
    [tray addLineToPoint:CGPointMake(4, 26)];
    [tray addLineToPoint:CGPointMake(10, 26)];
    [tray addLineToPoint:CGPointMake(12, 22)];
    [tray addLineToPoint:CGPointMake(18, 22)];
    [tray addLineToPoint:CGPointMake(20, 26)];
    [tray addLineToPoint:CGPointMake(26, 26)];
    [tray addLineToPoint:CGPointMake(26, 15)];
    [tray stroke];

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

static UIImage *TSCreateSettingsIcon(void)
{
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(30, 30), NO, 0.0);
    [[UIColor whiteColor] setFill];

    CGPoint center = CGPointMake(15, 15);
    CGFloat outerR = 12.0;
    CGFloat innerR = 8.5;
    CGFloat holeR  = 4.5;
    int numTeeth = 6;

    UIBezierPath *gear = [UIBezierPath bezierPath];
    for (int i = 0; i < numTeeth; i++) {
        CGFloat angle = (i * 2.0 * M_PI) / numTeeth;
        CGFloat halfTooth = (M_PI / numTeeth) * 0.45;
        CGFloat halfValley = (M_PI / numTeeth) * 0.55;

        CGFloat a1 = angle - halfTooth;
        CGFloat a2 = angle + halfTooth;

        CGPoint p1 = CGPointMake(center.x + innerR * cos(a1 - 0.2), center.y + innerR * sin(a1 - 0.2));
        CGPoint p2 = CGPointMake(center.x + outerR * cos(a1), center.y + outerR * sin(a1));
        CGPoint p3 = CGPointMake(center.x + outerR * cos(a2), center.y + outerR * sin(a2));
        CGPoint p4 = CGPointMake(center.x + innerR * cos(a2 + 0.2), center.y + innerR * sin(a2 + 0.2));

        if (i == 0) [gear moveToPoint:p1];
        else [gear addLineToPoint:p1];

        [gear addLineToPoint:p2];
        [gear addLineToPoint:p3];
        [gear addLineToPoint:p4];
    }
    [gear closePath];

    UIBezierPath *hole = [UIBezierPath bezierPathWithOvalInRect:CGRectMake(center.x - holeR, center.y - holeR, holeR * 2, holeR * 2)];
    [gear appendPath:hole];
    gear.usesEvenOddFillRule = YES;
    [gear fill];

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

@implementation TSTabBarController

- (void)viewDidLoad
{
    [super viewDidLoad];

    TSNodesViewController *nodesVC = [[TSNodesViewController alloc] init];
    UINavigationController *navNodes = [[UINavigationController alloc] initWithRootViewController:nodesVC];
    navNodes.tabBarItem = [[UITabBarItem alloc] initWithTitle:L(@"Machines") image:TSCreateMachinesIcon() tag:0];

    TSDiagnosticsViewController *diagVC = [[TSDiagnosticsViewController alloc] init];
    UINavigationController *navDiag = [[UINavigationController alloc] initWithRootViewController:diagVC];
    navDiag.tabBarItem = [[UITabBarItem alloc] initWithTitle:L(@"Diagnostics") image:TSCreateDiagnosticsIcon() tag:1];

    TSExitNodesViewController *exitVC = [[TSExitNodesViewController alloc] init];
    UINavigationController *navExit = [[UINavigationController alloc] initWithRootViewController:exitVC];
    navExit.tabBarItem = [[UITabBarItem alloc] initWithTitle:L(@"Exit Nodes") image:TSCreateExitNodesIcon() tag:2];

    TSTaildropViewController *dropVC = [[TSTaildropViewController alloc] init];
    UINavigationController *navDrop = [[UINavigationController alloc] initWithRootViewController:dropVC];
    navDrop.tabBarItem = [[UITabBarItem alloc] initWithTitle:L(@"Taildrop") image:TSCreateTaildropIcon() tag:3];

    TSSettingsViewController *settVC = [[TSSettingsViewController alloc] init];
    UINavigationController *navSett = [[UINavigationController alloc] initWithRootViewController:settVC];
    navSett.tabBarItem = [[UITabBarItem alloc] initWithTitle:L(@"Settings") image:TSCreateSettingsIcon() tag:4];

    self.viewControllers = @[navNodes, navDiag, navExit, navDrop, navSett];

    [self applyTheme];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(applyTheme) name:TSThemeDidChangeNotification object:nil];
}

- (void)applyTheme
{
    TSModernStyleTabBar(self.tabBar);
}

@end
