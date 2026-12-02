#import "TTResultsViewController.h"
#import "TTItineraryViewController.h"
#import "TTRowCell.h"
#import "TNCommon.h"

@interface TTResultsViewController ()
@property (nonatomic, copy) NSArray *itineraries;
@property (nonatomic, strong) TTPlace *from;
@property (nonatomic, strong) TTPlace *to;
@end

@implementation TTResultsViewController

- (instancetype)initWithItineraries:(NSArray *)itineraries from:(TTPlace *)from to:(TTPlace *)to
{
    self = [super initWithStyle:UITableViewStylePlain];
    if (self) {
        self.itineraries = itineraries;
        self.from = from;
        self.to = to;
        self.title = L(@"Connections");
    }
    return self;
}

- (void)viewDidLoad
{
    [super viewDidLoad];
    self.tableView.rowHeight = TTRowHeight;
}

static TTLeg *TTFirstRide(TTItinerary *it)
{
    for (TTLeg *leg in it.legs) if (![leg isWalk]) return leg;
    return nil;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section
{
    return [NSString stringWithFormat:@"%@ → %@", self.from.name, self.to.name];
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section { return self.itineraries.count; }

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath
{
    static NSString *identifier = @"itinerary";
    TTRowCell *cell = (TTRowCell *)[tableView dequeueReusableCellWithIdentifier:identifier];
    if (!cell) cell = [[TTRowCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:identifier];
    TTItinerary *it = self.itineraries[indexPath.row];
    TTLeg *ride = TTFirstRide(it);
    if (ride) [cell setBadge:ride.route ?: TTModeName(ride.mode) color:ride.color textColor:ride.textColor];
    else [cell setBadge:L(@"Walk") color:TTModeColor(@"WALK") textColor:[UIColor whiteColor]];
    cell.primaryLabel.text = [NSString stringWithFormat:@"%@ → %@", TTTimeString(it.start, it.tz), TTTimeString(it.end, it.tz)];
    NSMutableArray *names = [NSMutableArray array];
    for (TTLeg *leg in it.legs) {
        if ([leg isWalk]) continue;
        [names addObject:leg.route.length ? leg.route : TTModeName(leg.mode)];
    }
    NSString *transfers = it.transfers == 0 ? L(@"direct") : [NSString stringWithFormat:L(@"%ld transfers"), (long)it.transfers];
    if (it.transfers == 1) transfers = L(@"1 transfer");
    NSString *lines = names.count ? [names componentsJoinedByString:@" › "] : L(@"On foot");
    cell.secondaryLabel.text = [NSString stringWithFormat:@"%@ · %@", lines, transfers];
    UIColor *color = nil;
    NSString *status = ride ? TTDelayText([ride delayMinutes], ride.cancelled, ride.realTime, &color) : nil;
    [cell setTime:TTDurationString(it.duration) struck:NO status:status statusColor:color];
    cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath
{
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    [self.navigationController pushViewController:[[TTItineraryViewController alloc] initWithItinerary:self.itineraries[indexPath.row]]
                                         animated:YES];
}

@end
