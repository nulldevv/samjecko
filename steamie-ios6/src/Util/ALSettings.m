#import "ALSettings.h"
@implementation ALSettings
+ (void)registerDefaults
{
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    [defaults registerDefaults:@{@"darkTheme" : @YES}];
    if (![defaults boolForKey:@"SteamieDarkDefaultApplied"])
    {
        [defaults setBool:YES forKey:@"darkTheme"];
        [defaults setBool:YES forKey:@"SteamieDarkDefaultApplied"];
        [defaults synchronize];
    }
}
+ (void)save
{
    [[NSUserDefaults standardUserDefaults] synchronize];
}
+ (BOOL)darkTheme
{
    return [[NSUserDefaults standardUserDefaults] boolForKey:@"darkTheme"];
}
+ (void)setDarkTheme:(BOOL)value
{
    [[NSUserDefaults standardUserDefaults] setBool:value forKey:@"darkTheme"];
}
@end
