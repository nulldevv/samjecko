#import <UIKit/UIKit.h>

@class AUAccountListViewController;

@interface AUAppDelegate : UIResponder <UIApplicationDelegate>

@property (strong, nonatomic) UIWindow *window;
@property (strong, nonatomic) UINavigationController *navigationController;
@property (strong, nonatomic) AUAccountListViewController *listViewController;

@end
