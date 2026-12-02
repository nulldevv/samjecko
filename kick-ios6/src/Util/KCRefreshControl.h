#import <UIKit/UIKit.h>
// Uses UIKit's refresh control where available, with a small UIControl fallback on iOS 5.
@interface KCRefreshControl : UIControl
@property(nonatomic,strong) UIColor *tintColor;
@property(nonatomic,readonly,getter=isRefreshing) BOOL refreshing;
+ (instancetype)earlierControl;
- (void)beginRefreshing;
- (void)endRefreshing;
@end
@interface UITableViewController (KCEarlierRefreshControl)
@property(nonatomic,strong) KCRefreshControl *kcRefreshControl;
@end
UITableViewCell *KCDequeueTableCell(UITableView *table,NSString *identifier,Class cellClass);
