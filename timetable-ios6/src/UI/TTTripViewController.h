#import <UIKit/UIKit.h>
#import "TTModels.h"

// Shows the complete list of stops for a single vehicle / trip (route progression).
@interface TTTripViewController : UITableViewController
- (instancetype)initWithTripId:(NSString *)tripId title:(NSString *)title route:(NSString *)route color:(UIColor *)color textColor:(UIColor *)textColor;
- (instancetype)initWithLeg:(TTLeg *)leg;
@end
