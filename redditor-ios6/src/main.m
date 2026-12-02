#import <UIKit/UIKit.h>
#import "RDAppDelegate.h"

int main(int argc, char *argv[]) {
    @autoreleasepool {
        if (getenv("NK_SELFTEST")) {
            [[RDAppDelegate new] application:(UIApplication *)nil didFinishLaunchingWithOptions:nil];
            return 0;
        }
        return UIApplicationMain(argc, argv, nil, NSStringFromClass([RDAppDelegate class]));
    }
}
