#import <UIKit/UIKit.h>
#import "LXAppDelegate.h"

int main(int argc, char *argv[])
{
    @autoreleasepool {
        if (getenv("LX_CLI_TEST")) {
            LXAppDelegate *app = [LXAppDelegate new];
            [app application:[UIApplication sharedApplication] didFinishLaunchingWithOptions:nil];
            return 0;
        }
        return UIApplicationMain(argc, argv, nil, NSStringFromClass([LXAppDelegate class]));
    }
}
