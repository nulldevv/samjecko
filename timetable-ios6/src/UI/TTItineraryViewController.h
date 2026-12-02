#import <UIKit/UIKit.h>
#import "TTModels.h"

// The legs of one journey.
@interface TTItineraryViewController : UITableViewController
- (instancetype)initWithItinerary:(TTItinerary *)itinerary;
@end
