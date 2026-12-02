#import <UIKit/UIKit.h>
#import "TTModels.h"

// The journey planner: from, to, when; opens the results.
@interface TTPlannerViewController : UITableViewController
- (void)planFromPlace:(TTPlace *)from toPlace:(TTPlace *)to;
@end
