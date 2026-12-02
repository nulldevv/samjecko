#import "LXAppDelegate.h"
#import "LXTheme.h"
#import "LXCommon.h"

@implementation LXAppDelegate

- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions
{
    [LXThemeManager applyGlobalAppearance];

    self.window = [[UIWindow alloc] initWithFrame:[[UIScreen mainScreen] bounds]];
    self.browserViewController = [[LXBrowserViewController alloc] init];
    self.window.rootViewController = self.browserViewController;
    [self.window makeKeyAndVisible];

    // If launched via URL
    NSURL *launchURL = launchOptions[UIApplicationLaunchOptionsURLKey];
    if (launchURL) {
        [self handleIncomingURL:launchURL];
    }

    // CLI self-test trigger if requested
    if (getenv("LX_SELFTEST")) {
        LXLog(@"Running CLI self-test...");
        [self.browserViewController runSelfTestAndSaveLog:@"/var/tmp/lynxie-test.json"];
    }

    return YES;
}

- (BOOL)application:(UIApplication *)application openURL:(NSURL *)url sourceApplication:(NSString *)sourceApplication annotation:(id)annotation
{
    return [self handleIncomingURL:url];
}

- (BOOL)handleIncomingURL:(NSURL *)url
{
    if (!url) return NO;
    NSString *scheme = [url.scheme lowercaseString];
    if (![scheme isEqualToString:@"lynxie"] && ![scheme isEqualToString:@"lynx"]) {
        return NO;
    }

    NSString *host = url.host;
    if ([host isEqualToString:@"test"]) {
        [self.browserViewController runSelfTestAndSaveLog:@"/var/tmp/lynxie-test.json"];
        return YES;
    }

    if ([host isEqualToString:@"snapshot"]) {
        [self.browserViewController takeSnapshotToPath:@"/var/tmp/screen.png"];
        return YES;
    }

    if ([host isEqualToString:@"clickimage"]) {
        [self.browserViewController clickFirstImage];
        return YES;
    }

    if ([host isEqualToString:@"links"]) {
        [self.browserViewController openLinksList];
        return YES;
    }

    if ([host isEqualToString:@"bookmarks"]) {
        [self.browserViewController openBookmarks];
        return YES;
    }

    if ([host isEqualToString:@"tabs"]) {
        [self.browserViewController openTabs];
        return YES;
    }

    if ([host isEqualToString:@"settings"]) {
        [self.browserViewController openSettings];
        return YES;
    }

    if ([host isEqualToString:@"theme"]) {
        NSString *q = url.query;
        LXSettings *s = [LXSettings sharedSettings];
        if ([q rangeOfString:@"green"].location != NSNotFound) s.theme = LXThemeGreen;
        else if ([q rangeOfString:@"amber"].location != NSNotFound) s.theme = LXThemeAmber;
        else if ([q rangeOfString:@"night"].location != NSNotFound) s.theme = LXThemeNight;
        else if ([q rangeOfString:@"paper"].location != NSNotFound) s.theme = LXThemePaper;
        [s save];
        return YES;
    }

    if ([host isEqualToString:@"numbered"]) {
        NSString *q = url.query;
        LXSettings *s = [LXSettings sharedSettings];
        s.numberedLinks = ([q rangeOfString:@"1"].location != NSNotFound || [q rangeOfString:@"true"].location != NSNotFound);
        [s save];
        return YES;
    }

    if ([host isEqualToString:@"open"]) {
        NSString *query = url.query;
        if ([query hasPrefix:@"url="]) {
            NSString *target = [[query substringFromIndex:4] stringByReplacingPercentEscapesUsingEncoding:NSUTF8StringEncoding];
            [self.browserViewController loadURLString:target];
            return YES;
        }
    }

    // Direct url: lynxie:https://example.com or lynxie://example.com
    NSString *raw = url.resourceSpecifier;
    if ([raw hasPrefix:@"//"]) raw = [raw substringFromIndex:2];
    if (raw.length > 0) {
        if (![raw hasPrefix:@"http://"] && ![raw hasPrefix:@"https://"]) {
            raw = [NSString stringWithFormat:@"https://%@", raw];
        }
        [self.browserViewController loadURLString:raw];
        return YES;
    }

    return YES;
}

@end
