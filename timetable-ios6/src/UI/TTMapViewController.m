#import "TTMapViewController.h"
#import <MapKit/MapKit.h>
#import "TTLocation.h"
#import "TNCommon.h"

// Custom annotation for stops
@interface TTStopAnnotation : NSObject <MKAnnotation>
@property (nonatomic, assign) CLLocationCoordinate2D coordinate;
@property (nonatomic, copy) NSString *title;
@property (nonatomic, copy) NSString *subtitle;
@end

@implementation TTStopAnnotation
@end

@interface TTMapViewController () <MKMapViewDelegate>
@property (nonatomic, copy) NSArray *stops;
@property (nonatomic, strong) MKMapView *mapView;
@end

@implementation TTMapViewController

- (instancetype)initWithStops:(NSArray *)stops title:(NSString *)title
{
    self = [super init];
    if (self) {
        self.stops = stops;
        self.title = title.length ? title : L(@"Map");
    }
    return self;
}

- (void)viewDidLoad
{
    [super viewDidLoad];

    self.mapView = [[MKMapView alloc] initWithFrame:self.view.bounds];
    self.mapView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.mapView.delegate = self;
    self.mapView.showsUserLocation = YES;
    [self.view addSubview:self.mapView];

    [self populateAnnotations];
}

- (void)populateAnnotations
{
    NSMutableArray *annotations = [NSMutableArray array];
    CLLocationDegrees minLat = 90.0, maxLat = -90.0;
    CLLocationDegrees minLon = 180.0, maxLon = -180.0;
    BOOL hasPoints = NO;

    for (TTPlace *p in self.stops) {
        if (![p isKindOfClass:[TTPlace class]]) continue;
        if (p.lat != 0 && p.lon != 0) {
            hasPoints = YES;
            if (p.lat < minLat) minLat = p.lat;
            if (p.lat > maxLat) maxLat = p.lat;
            if (p.lon < minLon) minLon = p.lon;
            if (p.lon > maxLon) maxLon = p.lon;

            TTStopAnnotation *ann = [[TTStopAnnotation alloc] init];
            ann.coordinate = CLLocationCoordinate2DMake(p.lat, p.lon);
            ann.title = p.name;
            NSMutableArray *parts = [NSMutableArray array];
            if ([p modesText].length) [parts addObject:[p modesText]];
            if (p.area.length) [parts addObject:p.area];
            ann.subtitle = [parts componentsJoinedByString:@" · "];
            [annotations addObject:ann];
        }
    }

    [self.mapView addAnnotations:annotations];

    if (hasPoints) {
        CLLocationCoordinate2D center = CLLocationCoordinate2DMake((minLat + maxLat) / 2.0, (minLon + maxLon) / 2.0);
        MKCoordinateSpan span = MKCoordinateSpanMake(MAX(0.015, (maxLat - minLat) * 1.4),
                                                     MAX(0.015, (maxLon - minLon) * 1.4));
        [self.mapView setRegion:MKCoordinateRegionMake(center, span) animated:YES];
    } else {
        CLLocation *loc = [TTLocation shared].location;
        if (loc && loc.coordinate.latitude != 0) {
            [self.mapView setRegion:MKCoordinateRegionMakeWithDistance(loc.coordinate, 1500, 1500) animated:YES];
        } else {
            [self.mapView setRegion:MKCoordinateRegionMake(CLLocationCoordinate2DMake(50.083, 14.435), MKCoordinateSpanMake(0.05, 0.05)) animated:YES];
        }
    }
}

- (MKAnnotationView *)mapView:(MKMapView *)mapView viewForAnnotation:(id<MKAnnotation>)annotation
{
    if ([annotation isKindOfClass:[MKUserLocation class]]) {
        return nil; // Standard blue pulse
    }

    static NSString *pinId = @"stopPin";
    MKPinAnnotationView *pin = (MKPinAnnotationView *)[mapView dequeueReusableAnnotationViewWithIdentifier:pinId];
    if (!pin) {
        pin = [[MKPinAnnotationView alloc] initWithAnnotation:annotation reuseIdentifier:pinId];
        pin.pinColor = MKPinAnnotationColorRed;
        pin.animatesDrop = YES;
        pin.canShowCallout = YES;
    } else {
        pin.annotation = annotation;
    }
    return pin;
}

@end
