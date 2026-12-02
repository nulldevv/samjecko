#import "OGLocationViewController.h"
#import <MapKit/MapKit.h>
#import <CoreLocation/CoreLocation.h>
#import "OGTheme.h"
#import "OGCommon.h"
#import "OGClient.h"
#import "OGGeohash.h"
#import "TNSettings.h"
#import "TNUtils.h"

@interface OGLocationViewController () <UISearchBarDelegate, UITableViewDataSource, UITableViewDelegate, CLLocationManagerDelegate, UIActionSheetDelegate, UIAlertViewDelegate>
@property (nonatomic, strong) UISearchBar *searchBar;
@property (nonatomic, strong) MKMapView *mapView;
@property (nonatomic, strong) MKPointAnnotation *pin;
@property (nonatomic, strong) UITableView *resultsTable;
@property (nonatomic, strong) UILabel *coordLabel;
@property (nonatomic, strong) CLLocationManager *locManager;
@property (nonatomic, strong) NSArray *placeResults;
@property (nonatomic) double selectedLat;
@property (nonatomic) double selectedLon;
@property (nonatomic, copy) NSString *selectedName;
@end

@implementation OGLocationViewController

- (void)dealloc
{
    self.locManager.delegate = nil;
}

- (void)viewDidLoad
{
    [super viewDidLoad];
    self.title = L(@"Location");
    self.view.backgroundColor = [OGTheme obsidianBg];
    if ([self respondsToSelector:@selector(setEdgesForExtendedLayout:)]) {
        [self setValue:@(0) forKey:@"edgesForExtendedLayout"];
    }

    self.selectedLat = [TNSettings lastLatitude];
    self.selectedLon = [TNSettings lastLongitude];
    self.selectedName = [TNSettings lastLocationName];

    if (self.navigationController.viewControllers.count <= 1) {
        self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemCancel
                                                                                              target:self
                                                                                              action:@selector(onCancel)];
    }
    UIBarButtonItem *presetsBtn = [[UIBarButtonItem alloc] initWithTitle:L(@"Presets")
                                                                   style:UIBarButtonItemStylePlain
                                                                  target:self
                                                                  action:@selector(onPresets)];
    UIBarButtonItem *geoBtn = [[UIBarButtonItem alloc] initWithTitle:L(@"Geohash")
                                                               style:UIBarButtonItemStylePlain
                                                              target:self
                                                              action:@selector(onEnterGeohash)];
    self.navigationItem.rightBarButtonItems = @[presetsBtn, geoBtn];

    CGFloat w = self.view.bounds.size.width;
    CGFloat h = self.view.bounds.size.height;

    self.searchBar = [[UISearchBar alloc] initWithFrame:CGRectMake(0, 0, w, 44)];
    self.searchBar.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    self.searchBar.barStyle = UIBarStyleBlack;
    self.searchBar.placeholder = L(@"Search city or neighborhood...");
    self.searchBar.delegate = self;
    [self.view addSubview:self.searchBar];

    self.mapView = [[MKMapView alloc] initWithFrame:CGRectMake(0, 44, w, h - 134)];
    self.mapView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [self.view addSubview:self.mapView];

    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(onMapTapped:)];
    [self.mapView addGestureRecognizer:tap];

    self.pin = [[MKPointAnnotation alloc] init];
    [self updatePinLat:self.selectedLat lon:self.selectedLon name:self.selectedName recenter:YES];
    [self.mapView addAnnotation:self.pin];

    // Overlay search results table (hidden until search)
    self.resultsTable = [[UITableView alloc] initWithFrame:CGRectMake(0, 44, w, h - 134) style:UITableViewStylePlain];
    self.resultsTable.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.resultsTable.dataSource = self;
    self.resultsTable.delegate = self;
    [OGTheme styleTableView:self.resultsTable];
    self.resultsTable.hidden = YES;
    [self.view addSubview:self.resultsTable];

    // Bottom bar
    UIView *footer = [[UIView alloc] initWithFrame:CGRectMake(0, h - 90, w, 90)];
    footer.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleTopMargin;
    footer.backgroundColor = [OGTheme elevatedBg];
    [self.view addSubview:footer];

    UIView *topLine = [[UIView alloc] initWithFrame:CGRectMake(0, 0, w, 1)];
    topLine.backgroundColor = [OGTheme hairline];
    topLine.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    [footer addSubview:topLine];

    self.coordLabel = [[UILabel alloc] initWithFrame:CGRectMake(12, 6, w - 24, 22)];
    self.coordLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    self.coordLabel.backgroundColor = [UIColor clearColor];
    self.coordLabel.font = [UIFont systemFontOfSize:12.0f];
    self.coordLabel.textColor = [OGTheme textSecondary];
    [footer addSubview:self.coordLabel];
    [self refreshCoordLabel];

    UIButton *gpsBtn = [UIButton buttonWithType:UIButtonTypeCustom];
    gpsBtn.frame = CGRectMake(12, 34, (w - 32) * 0.36f, 42);
    gpsBtn.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleRightMargin;
    [OGTheme styleDarkButton:gpsBtn];
    [gpsBtn setTitle:L(@"Use GPS") forState:UIControlStateNormal];
    [gpsBtn addTarget:self action:@selector(onUseGPS) forControlEvents:UIControlEventTouchUpInside];
    [footer addSubview:gpsBtn];

    UIButton *applyBtn = [UIButton buttonWithType:UIButtonTypeCustom];
    applyBtn.frame = CGRectMake(12 + (w - 32) * 0.36f + 8, 34, (w - 32) * 0.64f, 42);
    applyBtn.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleLeftMargin;
    [OGTheme styleGoldButton:applyBtn];
    [applyBtn setTitle:L(@"Set Explore Location") forState:UIControlStateNormal];
    [applyBtn addTarget:self action:@selector(onApplyLocation) forControlEvents:UIControlEventTouchUpInside];
    [footer addSubview:applyBtn];
}

- (void)refreshCoordLabel
{
    NSString *geo = [OGGeohash encodeLatitude:self.selectedLat longitude:self.selectedLon];
    self.coordLabel.text = [NSString stringWithFormat:@"%@ • %.4f, %.4f • %@",
                            self.selectedName.length ? self.selectedName : L(@"Pin"),
                            self.selectedLat, self.selectedLon, [geo substringToIndex:MIN(7, geo.length)]];
}

- (void)updatePinLat:(double)lat lon:(double)lon name:(NSString *)name recenter:(BOOL)recenter
{
    self.selectedLat = lat;
    self.selectedLon = lon;
    if (name.length) self.selectedName = name;
    CLLocationCoordinate2D coord = CLLocationCoordinate2DMake(lat, lon);
    self.pin.coordinate = coord;
    self.pin.title = self.selectedName;
    if (recenter) {
        MKCoordinateRegion reg = MKCoordinateRegionMakeWithDistance(coord, 8000, 8000);
        [self.mapView setRegion:reg animated:YES];
    }
    [self refreshCoordLabel];
}

- (void)onMapTapped:(UITapGestureRecognizer *)gr
{
    [self.searchBar resignFirstResponder];
    CGPoint pt = [gr locationInView:self.mapView];
    CLLocationCoordinate2D coord = [self.mapView convertPoint:pt toCoordinateFromView:self.mapView];
    NSString *lbl = [NSString stringWithFormat:@"%.3f, %.3f", coord.latitude, coord.longitude];
    [self updatePinLat:coord.latitude lon:coord.longitude name:lbl recenter:NO];
}

- (void)onUseGPS
{
    if (![CLLocationManager locationServicesEnabled]) {
        [TNUtils alertWithTitle:L(@"Location") message:L(@"Location services are disabled in Settings.")];
        return;
    }
    if (!self.locManager) {
        self.locManager = [[CLLocationManager alloc] init];
        self.locManager.delegate = self;
        self.locManager.desiredAccuracy = kCLLocationAccuracyHundredMeters;
    }
    if ([self.locManager respondsToSelector:@selector(requestWhenInUseAuthorization)]) {
        [self.locManager performSelector:@selector(requestWhenInUseAuthorization)];
    }
    [self.locManager startUpdatingLocation];
}

- (void)locationManager:(CLLocationManager *)manager didUpdateLocations:(NSArray *)locations
{
    CLLocation *loc = [locations lastObject];
    if (!loc) return;
    [manager stopUpdatingLocation];
    [self updatePinLat:loc.coordinate.latitude lon:loc.coordinate.longitude name:L(@"Current GPS") recenter:YES];
}

- (void)locationManager:(CLLocationManager *)manager didUpdateToLocation:(CLLocation *)newLocation fromLocation:(CLLocation *)oldLocation
{
    if (!newLocation) return;
    [manager stopUpdatingLocation];
    [self updatePinLat:newLocation.coordinate.latitude lon:newLocation.coordinate.longitude name:L(@"Current GPS") recenter:YES];
}

- (void)locationManager:(CLLocationManager *)manager didFailWithError:(NSError *)error
{
    [manager stopUpdatingLocation];
    [TNUtils alertWithTitle:L(@"GPS Error") message:error.localizedDescription];
}

- (void)onCancel
{
    [self.navigationController dismissViewControllerAnimated:YES completion:nil];
}

- (void)onEnterGeohash
{
    UIAlertView *av = [[UIAlertView alloc] initWithTitle:L(@"Set Location by Geohash")
                                                 message:L(@"Enter geohash (e.g. u2fk8c7):")
                                                delegate:self
                                       cancelButtonTitle:L(@"Cancel")
                                       otherButtonTitles:L(@"Go"), nil];
    av.alertViewStyle = UIAlertViewStylePlainTextInput;
    [av textFieldAtIndex:0].autocapitalizationType = UITextAutocapitalizationTypeNone;
    [av show];
}

- (void)alertView:(UIAlertView *)alertView clickedButtonAtIndex:(NSInteger)buttonIndex
{
    if (buttonIndex == 1) {
        NSString *gh = [[alertView textFieldAtIndex:0].text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        double lat = 0, lon = 0;
        if (gh.length > 0 && [OGGeohash decodeGeohash:gh latitude:&lat longitude:&lon]) {
            [self updatePinLat:lat lon:lon name:gh recenter:YES];
        } else {
            [TNUtils alertWithTitle:L(@"Invalid Geohash") message:L(@"Could not decode the entered geohash.")];
        }
    }
}

- (void)onPresets
{
    UIActionSheet *sheet = [[UIActionSheet alloc] initWithTitle:L(@"Quick Cities")
                                                       delegate:self
                                              cancelButtonTitle:L(@"Cancel")
                                         destructiveButtonTitle:nil
                                              otherButtonTitles:@"Prague, CZ", @"Berlin, DE", @"London, UK", @"New York, US", @"Tokyo, JP", @"Madrid, ES", nil];
    sheet.actionSheetStyle = UIActionSheetStyleBlackTranslucent;
    [sheet showInView:self.view];
}

- (void)actionSheet:(UIActionSheet *)actionSheet clickedButtonAtIndex:(NSInteger)buttonIndex
{
    struct { double lat; double lon; __unsafe_unretained NSString *name; } cities[] = {
        { 50.0755,  14.4378, @"Prague" },
        { 52.5200,  13.4050, @"Berlin" },
        { 51.5074,  -0.1278, @"London" },
        { 40.7580, -73.9855, @"New York" },
        { 35.6595, 139.7004, @"Tokyo" },
        { 40.4168,  -3.7038, @"Madrid" },
    };
    if (buttonIndex >= 0 && buttonIndex < 6) {
        [self updatePinLat:cities[buttonIndex].lat lon:cities[buttonIndex].lon name:cities[buttonIndex].name recenter:YES];
    }
}

- (void)onApplyLocation
{
    [[OGClient shared] setLocationLatitude:self.selectedLat
                                 longitude:self.selectedLon
                              locationName:self.selectedName
                                completion:^(NSError *error) {
                                    if (error) {
                                        [TNUtils alertWithTitle:L(@"Location Update") message:error.localizedDescription];
                                        return;
                                    }
                                    if (self.onLocationSelected) {
                                        self.onLocationSelected(self.selectedLat, self.selectedLon, self.selectedName);
                                    }
                                    [self.navigationController dismissViewControllerAnimated:YES completion:nil];
                                }];
}

#pragma mark - Search Bar

- (void)searchBarSearchButtonClicked:(UISearchBar *)searchBar
{
    [searchBar resignFirstResponder];
    NSString *q = searchBar.text;
    if (!q.length) return;
    [[OGClient shared] searchPlacesNamed:q completion:^(NSArray *places, NSError *error) {
        if (error) {
            [TNUtils alertWithTitle:L(@"Place Search") message:error.localizedDescription];
            return;
        }
        self.placeResults = places;
        self.resultsTable.hidden = (places.count == 0);
        [self.resultsTable reloadData];
    }];
}

- (void)searchBar:(UISearchBar *)searchBar textDidChange:(NSString *)searchText
{
    if (!searchText.length) {
        self.resultsTable.hidden = YES;
    }
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section
{
    return self.placeResults.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath
{
    static NSString *cid = @"PlaceCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:cid];
    if (!cell) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:cid];
    cell.backgroundColor = [OGTheme cardBg];
    cell.textLabel.textColor = [OGTheme textPrimary];
    cell.detailTextLabel.textColor = [OGTheme textSecondary];
    OGPlaceResult *p = [self.placeResults objectAtIndex:indexPath.row];
    cell.textLabel.text = p.name;
    cell.detailTextLabel.text = p.address;
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath
{
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    OGPlaceResult *p = [self.placeResults objectAtIndex:indexPath.row];
    self.resultsTable.hidden = YES;
    [self.searchBar resignFirstResponder];
    [self updatePinLat:p.lat lon:p.lon name:p.name recenter:YES];
}

@end
