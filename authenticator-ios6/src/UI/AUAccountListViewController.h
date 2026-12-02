#import <UIKit/UIKit.h>

@interface AUAccountListViewController : UIViewController <UITableViewDataSource, UITableViewDelegate, UISearchBarDelegate, UIActionSheetDelegate>

@property (nonatomic, strong, readonly) UITableView *tableView;

- (void)reloadAccounts;

@end
