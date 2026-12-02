#import <UIKit/UIKit.h>
#import "TTModels.h"

// The journeys found, one row each.
@interface TTResultsViewController : UITableViewController
- (instancetype)initWithItineraries:(NSArray *)itineraries from:(TTPlace *)from to:(TTPlace *)to;
@end
