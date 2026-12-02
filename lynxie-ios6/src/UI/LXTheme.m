#import "LXTheme.h"

@implementation LXThemeManager

+ (instancetype)sharedManager
{
    static LXThemeManager *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[LXThemeManager alloc] init];
    });
    return instance;
}

+ (UIColor *)navBarTintColor
{
    // iOS 6 authentic brushed slate-charcoal navigation bar
    return [UIColor colorWithRed:48.0/255.0 green:54.0/255.0 blue:65.0/255.0 alpha:1.0];
}

+ (UIColor *)toolBarTintColor
{
    return [UIColor colorWithRed:36.0/255.0 green:41.0/255.0 blue:50.0/255.0 alpha:1.0];
}

+ (UIColor *)addressBarBackgroundColor
{
    return [UIColor colorWithWhite:1.0 alpha:0.95];
}

+ (UIColor *)addressBarBorderColor
{
    return [UIColor colorWithWhite:0.2 alpha:0.4];
}

+ (UIColor *)gsmBadgeBackgroundColor
{
    return [UIColor colorWithRed:28.0/255.0 green:32.0/255.0 blue:40.0/255.0 alpha:1.0];
}

+ (UIColor *)gsmBadgeTextColor
{
    return [UIColor colorWithRed:76.0/255.0 green:217.0/255.0 blue:100.0/255.0 alpha:1.0]; // Terminal bright green accent
}

+ (void)applyGlobalAppearance
{
    [[UINavigationBar appearance] setTintColor:[self navBarTintColor]];
    [[UIToolbar appearance] setTintColor:[self toolBarTintColor]];
}

@end
