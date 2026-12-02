#import <UIKit/UIKit.h>
#import "MBAppDelegate.h"

int main(int argc, char *argv[]) {
    @autoreleasepool {
        if (getenv("NK_SELFTEST")) {
            [[MBAppDelegate new] application:(UIApplication *)nil didFinishLaunchingWithOptions:nil];
            return 0;
        }
        return UIApplicationMain(argc, argv, nil, NSStringFromClass([MBAppDelegate class]));
    }
}
