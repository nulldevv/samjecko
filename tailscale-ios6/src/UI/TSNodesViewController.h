#import <UIKit/UIKit.h>

@interface TSNodesViewController : UIViewController <UITableViewDataSource, UITableViewDelegate, UISearchBarDelegate>

- (void)refreshNodes;
- (void)activateDemoMode;
- (void)pushFirstNodeDetail;

@end
