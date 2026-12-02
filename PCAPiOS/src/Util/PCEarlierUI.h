#import <UIKit/UIKit.h>

void PCRegisterCell(UITableView *table, Class cls, NSString *identifier);
UITableViewCell *PCDequeueCell(UITableView *table, NSString *identifier);
void PCMinimumScale(UILabel *label, CGFloat factor);
UIControl *PCInstallRefresh(UITableViewController *controller, UIColor *color, id target, SEL action);
BOOL PCRefreshRefreshing(UIControl *control);
void PCEndRefresh(UIControl *control);
void PCStylePlaceholder(UISearchBar *bar, UIColor *color);
void PCExcludeFromBackup(NSString *path);
UIImage *PCStretchImage(UIImage *image, UIEdgeInsets insets);
void PCShareOrCopyText(NSString *text, UIViewController *presenter);

@interface PCEarlierUI : NSObject

+ (void)attachRefreshControlToTableView:(UITableView *)tableView target:(id)target action:(SEL)action;
+ (void)endRefreshing:(id)refreshControl;
+ (void)presentShareForText:(NSString *)text
                   fromRect:(CGRect)rect
                     inView:(UIView *)view
             viewController:(UIViewController *)vc;

@end
