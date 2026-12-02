#import <UIKit/UIKit.h>
#import "TVAppDelegate.h"

int main(int argc, char *argv[]) {
    @autoreleasepool {
        if (getenv("NK_SELFTEST")) {
            [[TVAppDelegate new] application:[UIApplication sharedApplication] didFinishLaunchingWithOptions:nil];
            return 0;
        }
        return UIApplicationMain(argc, argv, nil, NSStringFromClass([TVAppDelegate class]));
    }
}
