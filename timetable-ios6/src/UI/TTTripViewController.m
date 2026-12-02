#import "TTTripViewController.h"
#import "TTAPI.h"
#import "TNCommon.h"

@interface TTTripViewController ()
@property (nonatomic, copy) NSString *tripId;
@property (nonatomic, copy) NSString *tripTitle;
@property (nonatomic, copy) NSString *route;
@property (nonatomic, strong) UIColor *routeColor;
@property (nonatomic, strong) UIColor *routeTextColor;
@property (nonatomic, strong) TTLeg *leg;
@property (nonatomic, copy) NSArray *stops; // TTStopCall or NSDictionary
@property (nonatomic, strong) TNHTTPTask *task;
@property (nonatomic, strong) UIActivityIndicatorView *spinner;
@property (nonatomic, copy) NSString *errorText;
@end

@implementation TTTripViewController

- (instancetype)initWithTripId:(NSString *)tripId title:(NSString *)title route:(NSString *)route color:(UIColor *)color textColor:(UIColor *)textColor
{
    self = [super initWithStyle:UITableViewStylePlain];
    if (self) {
        self.tripId = tripId;
        self.tripTitle = title ?: L(@"Route");
        self.route = route;
        self.routeColor = color;
        self.routeTextColor = textColor;
        self.title = self.route.length ? [NSString stringWithFormat:@"%@ · %@", self.route, self.tripTitle] : self.tripTitle;
    }
    return self;
}

- (instancetype)initWithLeg:(TTLeg *)leg
{
    self = [super initWithStyle:UITableViewStylePlain];
    if (self) {
        self.leg = leg;
        self.tripId = leg.tripId;
        self.tripTitle = leg.headsign ?: leg.toName;
        self.route = leg.route;
        self.routeColor = leg.color;
        self.routeTextColor = leg.textColor;
        self.title = self.route.length ? [NSString stringWithFormat:@"%@ · %@", self.route, self.tripTitle] : self.tripTitle;
    }
    return self;
}

- (void)dealloc
{
    [self.task cancel];
}

- (void)viewDidLoad
{
    [super viewDidLoad];
    self.tableView.rowHeight = 46;

    if (self.leg && self.leg.intermediateStopCalls.count) {
        [self buildStopsListFromLeg:self.leg];
    } else if (self.tripId.length) {
        [self loadTrip];
    }
}

- (void)buildStopsListFromLeg:(TTLeg *)leg
{
    NSMutableArray *all = [NSMutableArray array];

    // First stop (origin)
    TTStopCall *first = [[TTStopCall alloc] init];
    first.name = leg.fromName;
    first.track = leg.fromTrack;
    first.departure = leg.start;
    first.scheduledDeparture = leg.scheduledStart;
    first.realTime = leg.realTime;
    first.cancelled = leg.cancelled;
    [all addObject:first];

    // Intermediate stops
    if (leg.intermediateStopCalls.count) {
        [all addObjectsFromArray:leg.intermediateStopCalls];
    }

    // Last stop (destination)
    TTStopCall *last = [[TTStopCall alloc] init];
    last.name = leg.toName;
    last.track = leg.toTrack;
    last.arrival = leg.end;
    last.scheduledArrival = leg.scheduledEnd;
    last.realTime = leg.realTime;
    last.cancelled = leg.cancelled;
    [all addObject:last];

    self.stops = all;
    [self refreshFooter];
    [self.tableView reloadData];
}

- (void)loadTrip
{
    self.spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleGray];
    self.spinner.center = CGPointMake(self.view.bounds.size.width / 2, 80);
    [self.spinner startAnimating];
    self.tableView.tableHeaderView = self.spinner;

    __weak TTTripViewController *weakSelf = self;
    self.task = [TTAPI tripDetails:self.tripId completion:^(TTLeg *tripLeg, NSError *error) {
        TTTripViewController *s = weakSelf;
        if (!s) return;
        [s.spinner stopAnimating];
        s.tableView.tableHeaderView = nil;
        if (tripLeg) {
            s.leg = tripLeg;
            if (!s.route.length) s.route = tripLeg.route;
            if (!s.routeColor) s.routeColor = tripLeg.color;
            if (!s.routeTextColor) s.routeTextColor = tripLeg.textColor;
            [s buildStopsListFromLeg:tripLeg];
        } else {
            s.errorText = error.localizedDescription ?: L(@"Could not load stops for this route.");
            [s refreshFooter];
            [s.tableView reloadData];
        }
    }];
}

- (void)refreshFooter
{
    NSString *footer = self.errorText;
    if (!footer && self.stops.count) {
        footer = [NSString stringWithFormat:L(@"%ld stops total"), (long)self.stops.count];
    }
    if (!footer) { self.tableView.tableFooterView = [[UIView alloc] initWithFrame:CGRectZero]; return; }

    UILabel *label = [[UILabel alloc] initWithFrame:CGRectMake(0, 0, self.tableView.bounds.size.width, 44)];
    label.text = footer;
    label.textAlignment = UITextAlignmentCenter;
    label.font = [UIFont systemFontOfSize:13];
    label.textColor = self.errorText ? [UIColor colorWithRed:0.8 green:0.1 blue:0.1 alpha:1] : [UIColor grayColor];
    label.backgroundColor = [UIColor clearColor];
    label.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    self.tableView.tableFooterView = label;
}

#pragma mark - Table View

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section
{
    return self.stops.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath
{
    static NSString *cellId = @"tripStopCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:cellId];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:cellId];
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
    }

    TTStopCall *call = self.stops[indexPath.row];
    BOOL isFirst = (indexPath.row == 0);
    BOOL isLast = (indexPath.row == (NSInteger)self.stops.count - 1);

    cell.textLabel.font = (isFirst || isLast) ? [UIFont boldSystemFontOfSize:15] : [UIFont systemFontOfSize:14];
    cell.textLabel.text = call.name ?: @"--";

    NSDate *time = call.departure ?: call.arrival ?: call.scheduledDeparture ?: call.scheduledArrival;
    NSString *timeStr = TTTimeString(time, self.leg.tz);

    NSMutableArray *details = [NSMutableArray array];
    if (timeStr.length) [details addObject:timeStr];
    if (call.track.length) [details addObject:[NSString stringWithFormat:L(@"platform %@"), call.track]];
    if (call.cancelled) [details addObject:L(@"Cancelled")];

    cell.detailTextLabel.text = [details componentsJoinedByString:@" · "];
    cell.detailTextLabel.textColor = call.cancelled ? [UIColor redColor] : [UIColor grayColor];

    return cell;
}

@end
