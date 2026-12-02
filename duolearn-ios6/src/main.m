#import <UIKit/UIKit.h>
#import "DLAppDelegate.h"

int main(int argc, char *argv[]) {
    @autoreleasepool {
        if (getenv("NK_SELFTEST")) {
            [[DLAppDelegate new] application:nil didFinishLaunchingWithOptions:nil];
            return 0;
        }
        return UIApplicationMain(argc, argv, nil, NSStringFromClass([DLAppDelegate class]));
    }
}
