#import <UIKit/UIKit.h>
#import "CWAppDelegate.h"

int main(int argc, char *argv[]) {
    @autoreleasepool {
        if (getenv("NK_SELFTEST")) {
            [[CWAppDelegate new] application:(UIApplication *)nil didFinishLaunchingWithOptions:nil];
            return 0;
        }
        return UIApplicationMain(argc, argv, nil, NSStringFromClass([CWAppDelegate class]));
    }
}
