#import <Foundation/Foundation.h>
#import <CoreLocation/CoreLocation.h>

extern NSString * const TTLocationDidChangeNotification;

// The device location: one fix is enough (stops near you), so updates stop after a good one.
@interface TTLocation : NSObject <CLLocationManagerDelegate>
+ (TTLocation *)shared;
@property (nonatomic, readonly) CLLocation *location;      // last fix, nil before the first
@property (nonatomic, readonly) BOOL denied;
@property (nonatomic, readonly) BOOL locating;
- (void)refresh;
@end
