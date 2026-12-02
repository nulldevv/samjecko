#import <UIKit/UIKit.h>
// Uses UIKit's refresh control where available, with a small UIControl fallback on iOS 5.
@interface TWRefreshControl : UIControl
@property(nonatomic,strong) UIColor *tintColor;
@property(nonatomic,readonly,getter=isRefreshing) BOOL refreshing;
+ (instancetype)earlierControl;
- (void)beginRefreshing;
- (void)endRefreshing;
@end
@interface UITableViewController (TWEarlierRefreshControl)
@property(nonatomic,strong) TWRefreshControl *twRefreshControl;
@end
UITableViewCell *TWDequeueTableCell(UITableView *table,NSString *identifier,Class cellClass);
