#import <UIKit/UIKit.h>
#import "TTModels.h"

// The departure board of a stop: live delays, platforms, cancellations; refreshes itself every 30 seconds.
@interface TTDeparturesViewController : UITableViewController
- (instancetype)initWithStop:(TTPlace *)stop;
@end
