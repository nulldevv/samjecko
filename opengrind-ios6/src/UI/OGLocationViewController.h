#import <UIKit/UIKit.h>

@interface OGLocationViewController : UIViewController

@property (nonatomic, copy) void (^onLocationSelected)(double lat, double lon, NSString *name);

@end
