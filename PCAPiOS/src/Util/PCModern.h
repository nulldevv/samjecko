// PCModern.h - the iOS 6 look on iOS 7 and newer (armv7 on iOS 7-10, arm64 on iOS 14-17).
#import <UIKit/UIKit.h>

BOOL PCModernIOS(void);
void PCModernSetUp(UIBarStyle defaultBarStyle);
void PCModernSetUpWithoutSkin(void);
void PCModernApplyNavigationBarBackground(UINavigationBar *bar, UIImage *image, NSDictionary *titleAttributes,
                                          UIImage *buttonImage, UIImage *buttonImageHighlighted, NSDictionary *buttonTitleAttributes);
void PCModernApplyTabBarBackground(UITabBar *bar, UIImage *image);
UITextField *PCModernSearchBarTextField(UISearchBar *bar);
void PCModernKeepScrollViewInsets(UIScrollView *scrollView);
void PCModernDisableSwipeBack(UINavigationController *nav);
void PCModernStatusBarChanged(UIViewController *vc);
UIEdgeInsets PCSafeAreaInsets(UIView *view);
UIEdgeInsets PCScreenSafeAreaInsets(void);
CGFloat PCModernTopInset(UIView *view, CGFloat ios6Value);
CGFloat PCModernGroupedCellMargins(CGFloat ios6Margins);
void PCModernStyleNavigationBar(UINavigationBar *bar);
void PCModernStyleToolbar(UIToolbar *bar);
void PCModernStyleSearchBar(UISearchBar *bar);
void PCModernStyleTabBar(UITabBar *bar);
void PCModernSetTableViewDark(UITableView *tableView, BOOL dark);
UIStatusBarStyle PCModernStatusBarStyle(UIStatusBarStyle ios6Style);
void PCModernRequestNotificationPermission(void);
