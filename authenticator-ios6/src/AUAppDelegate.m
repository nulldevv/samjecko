#import "AUAppDelegate.h"
#import "AUAccountListViewController.h"
#import "AUAccountStore.h"
#import "AUURIParser.h"
#import "AUTheme.h"
#import "AUCompatibility.h"

@implementation AUAppDelegate

- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
    self.window = [[UIWindow alloc] initWithFrame:[[UIScreen mainScreen] bounds]];
    
    // Appearance styling
    UIColor *navColor = [[AUTheme sharedTheme] navBarTintColor];
    [[UINavigationBar appearance] setTintColor:navColor];
    [[UIBarButtonItem appearance] setTintColor:navColor];
    
    // Populate starter demo accounts on first install if store is completely empty
    if ([AUAccountStore sharedStore].accounts.count == 0) {
        NSUserDefaults *defs = [NSUserDefaults standardUserDefaults];
        if (![defs boolForKey:@"AUFirstLaunchDone"]) {
            [defs setBool:YES forKey:@"AUFirstLaunchDone"];
            [defs synchronize];
            
            // JBSWY3DPEHPK3PXP is standard base32 test key for "Hello!\xde\xad\xbe\xef"
            AUAccount *demo1 = [AUAccount accountWithSecret:@"JBSWY3DPEHPK3PXP" name:@"demo@gmail.com" issuer:@"Google"];
            AUAccount *demo2 = [AUAccount accountWithSecret:@"KVKFKRCPNZQUYMLX" name:@"octocat" issuer:@"GitHub"];
            [[AUAccountStore sharedStore] addAccounts:@[demo1, demo2]];
        }
    }
    
    _listViewController = [[AUAccountListViewController alloc] init];
    _navigationController = [[UINavigationController alloc] initWithRootViewController:_listViewController];
    
    self.window.rootViewController = _navigationController;
    [self.window makeKeyAndVisible];
    
    // Handle URL launch if launched from URL
    NSURL *url = launchOptions[UIApplicationLaunchOptionsURLKey];
    if (url) {
        [self handleIncomingURL:url];
    }
    
    return YES;
}

- (BOOL)application:(UIApplication *)application openURL:(NSURL *)url sourceApplication:(NSString *)sourceApplication annotation:(id)annotation {
    return [self handleIncomingURL:url];
}

- (BOOL)handleIncomingURL:(NSURL *)url {
    if (!url) return NO;
    
    NSError *error = nil;
    NSArray<AUAccount *> *imported = [AUURIParser parseAccountsFromText:[url absoluteString] error:&error];
    if (imported.count > 0) {
        NSUInteger added = [[AUAccountStore sharedStore] addAccounts:imported];
        NSString *msg = [NSString stringWithFormat:NSLocalizedString(@"Imported %lu account(s) via URL link!", @"URL import alert"), (unsigned long)added];
        UIAlertView *alert = [[UIAlertView alloc] initWithTitle:NSLocalizedString(@"Account Imported", @"Alert")
                                                        message:msg
                                                       delegate:nil
                                              cancelButtonTitle:NSLocalizedString(@"OK", @"OK")
                                              otherButtonTitles:nil];
        [alert show];
        [_listViewController reloadAccounts];
        return YES;
    }
    return NO;
}

@end
