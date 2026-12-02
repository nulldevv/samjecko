#import <UIKit/UIKit.h>
#import "TTModels.h"

typedef void (^TTPlacePicked)(TTPlace *place);

// Search, favourites and stops near you. In "pick" mode (the journey planner) it also finds addresses and offers the
// current location, and calls the block instead of opening the departures.
@interface TTStopsViewController : UITableViewController <UISearchBarDelegate>
- (instancetype)init;
- (instancetype)initForPicking:(TTPlacePicked)picked;
- (void)searchForText:(NSString *)text;
- (void)openFirstResult;
@end
