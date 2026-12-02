#import <UIKit/UIKit.h>
#import "TTModels.h"

// Shows a full screen OpenStreetMap web view with stop pins or route polyline.
@interface TTMapViewController : UIViewController
- (instancetype)initWithStops:(NSArray *)stops title:(NSString *)title;
@end
