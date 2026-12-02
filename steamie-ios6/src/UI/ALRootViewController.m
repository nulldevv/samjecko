#import "ALRootViewController.h"
#import "ALCommon.h"
#import "ALTheme.h"
#import "STControllers.h"
#import "STSteam.h"
@implementation ALRootViewController
- (void)viewDidLoad
{
    [super viewDidLoad];
    ALTheme *t = [ALTheme shared];
    NSArray *vcs = @[
        [[STStoreController alloc] initWithStyle:UITableViewStylePlain],
        [[STLibraryController alloc] initWithStyle:UITableViewStylePlain],
        [[STSettingsController alloc] initWithStyle:UITableViewStyleGrouped],
        [[STProfileController alloc] initWithStyle:UITableViewStyleGrouped]
    ];
    NSArray *titles = @[
        STText(@"Store", @"Obchod"), STText(@"Library", @"Knihovna"), STText(@"Settings", @"Nastavení"),
        STText(@"Profile", @"Profil")
    ];
    NSArray *icons = @[ [t tabIconHome], [t tabIconLibrary], [t tabIconSettings], [t tabIconSubscriptions] ];
    NSMutableArray *navs = [NSMutableArray array];
    for (NSUInteger i = 0; i < vcs.count; i++)
    {
        UIViewController *v = vcs[i];
        v.title = titles[i];
        UINavigationController *n = [[UINavigationController alloc] initWithRootViewController:v];
        n.tabBarItem = [[UITabBarItem alloc] initWithTitle:titles[i] image:icons[i] tag:(NSInteger)i];
        [navs addObject:n];
    }
    self.viewControllers = navs;
    [self theme];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(theme)
                                                 name:ALThemeDidChangeNotification
                                               object:nil];
}
- (void)theme
{
    ALTheme *t = [ALTheme shared];
    [t applyToTabBar:self.tabBar];
    for (UINavigationController *n in self.viewControllers)
        [t applyToNavigationBar:n.navigationBar];
    [[UIApplication sharedApplication] setStatusBarStyle:t.statusBarStyle animated:NO];
}
- (void)dealloc
{
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}
- (void)selectTab:(NSInteger)i
{
    if (i >= 0 && i < (NSInteger)self.viewControllers.count)
        self.selectedIndex = (NSUInteger)i;
}
- (BOOL)shouldAutorotate
{
    return YES;
}
- (NSUInteger)supportedInterfaceOrientations
{
    return UIInterfaceOrientationMaskAll;
}
@end
