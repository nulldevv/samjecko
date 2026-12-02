#import "TTLocation.h"
#import "TNCommon.h"

NSString * const TTLocationDidChangeNotification = @"TTLocationDidChangeNotification";

@interface TTLocation ()
@property (nonatomic, strong) CLLocationManager *manager;
@property (nonatomic, strong) CLLocation *location;
@property (nonatomic) BOOL denied;
@property (nonatomic) BOOL locating;
@end

@implementation TTLocation

+ (TTLocation *)shared
{
    static TTLocation *instance;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ instance = [[TTLocation alloc] init]; });
    return instance;
}

- (void)post
{
    TNMain(^{ [[NSNotificationCenter defaultCenter] postNotificationName:TTLocationDidChangeNotification object:nil]; });
}

- (void)refresh
{
    if (![CLLocationManager locationServicesEnabled]) { self.denied = YES; [self post]; return; }
    if (!self.manager) {
        self.manager = [[CLLocationManager alloc] init];
        self.manager.delegate = self;
        self.manager.desiredAccuracy = kCLLocationAccuracyHundredMeters;
    }
    self.denied = NO;
    self.locating = YES;
    [self.manager startUpdatingLocation];
    [self post];
    // give up after a while so that the spinner does not run forever indoors
    [self performSelector:@selector(giveUp) withObject:nil afterDelay:25.0];
}

- (void)giveUp
{
    if (!self.locating) return;
    self.locating = NO;
    [self.manager stopUpdatingLocation];
    [self post];
}

- (void)locationManager:(CLLocationManager *)manager didUpdateToLocation:(CLLocation *)newLocation fromLocation:(CLLocation *)oldLocation
{
    if (!newLocation || newLocation.horizontalAccuracy < 0) return;
    // a cached fix older than a minute is ignored while the manager works on a fresh one
    if (fabs([newLocation.timestamp timeIntervalSinceNow]) > 60) return;
    self.location = newLocation;
    if (newLocation.horizontalAccuracy <= 500) {
        self.locating = NO;
        [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(giveUp) object:nil];
        [manager stopUpdatingLocation];
    }
    [self post];
}

- (void)locationManager:(CLLocationManager *)manager didFailWithError:(NSError *)error
{
    if (error.code == kCLErrorDenied) {
        self.denied = YES;
        self.locating = NO;
        [manager stopUpdatingLocation];
        [self post];
    }
}

@end
