#import "TTDeparturesViewController.h"
#import "TTTripViewController.h"
#import "TTRowCell.h"
#import "TTAPI.h"
#import "TTStore.h"
#import "TTIcons.h"
#import "TNCommon.h"

@interface TTDeparturesViewController () <UIActionSheetDelegate>
@property (nonatomic, strong) TTPlace *stop;
@property (nonatomic, copy) NSArray *allDepartures;
@property (nonatomic, copy) NSArray *departures;
@property (nonatomic, strong) TNHTTPTask *task;
@property (nonatomic, strong) NSTimer *timer;
@property (nonatomic, strong) UIControl *refresher;
@property (nonatomic, strong) NSDate *updated;
@property (nonatomic, copy) NSString *errorText;
@property (nonatomic) BOOL loading;
@property (nonatomic, copy) NSString *selectedTrack; // nil = all
@property (nonatomic, copy) NSString *selectedMode;  // nil = all
@property (nonatomic, strong) UISegmentedControl *modeSegment;
@property (nonatomic, copy) NSArray *availableTracks;
@end

@implementation TTDeparturesViewController

- (instancetype)initWithStop:(TTPlace *)stop
{
    self = [super initWithStyle:UITableViewStylePlain];
    if (self) {
        self.stop = stop;
        self.title = stop.name;
    }
    return self;
}

- (void)dealloc
{
    [self.timer invalidate];
    [self.task cancel];
}

- (void)viewDidLoad
{
    [super viewDidLoad];
    self.tableView.rowHeight = TTRowHeight;
    self.refresher = TNInstallRefresh(self, nil, self, @selector(reload));
    [self setupHeaderControls];
    [self updateNavButtons];
    [self reload];
}

- (void)setupHeaderControls
{
    UIView *header = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 320, 44)];
    header.backgroundColor = [UIColor colorWithRed:0.92 green:0.92 blue:0.94 alpha:1];

    NSArray *items = @[ L(@"All"), L(@"Buses"), L(@"Trams"), L(@"Trains") ];
    self.modeSegment = [[UISegmentedControl alloc] initWithItems:items];
    self.modeSegment.segmentedControlStyle = UISegmentedControlStyleBar;
    self.modeSegment.tintColor = [UIColor colorWithRed:0.25 green:0.35 blue:0.45 alpha:1];
    self.modeSegment.selectedSegmentIndex = 0;
    self.modeSegment.frame = CGRectMake(10, 6, 300, 32);
    self.modeSegment.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    [self.modeSegment addTarget:self action:@selector(modeSegmentChanged) forControlEvents:UIControlEventValueChanged];
    [header addSubview:self.modeSegment];

    UIView *sep = [[UIView alloc] initWithFrame:CGRectMake(0, 43.5, 320, 0.5)];
    sep.backgroundColor = [UIColor colorWithWhite:0.75 alpha:1];
    sep.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleTopMargin;
    [header addSubview:sep];

    self.tableView.tableHeaderView = header;
}

- (void)modeSegmentChanged
{
    NSInteger idx = self.modeSegment.selectedSegmentIndex;
    if (idx == 1) self.selectedMode = @"BUS";
    else if (idx == 2) self.selectedMode = @"TRAM";
    else if (idx == 3) self.selectedMode = @"RAIL";
    else self.selectedMode = nil;
    [self applyFilter];
}

- (void)viewWillAppear:(BOOL)animated
{
    [super viewWillAppear:animated];
    [self.timer invalidate];
    self.timer = [NSTimer scheduledTimerWithTimeInterval:30 target:self selector:@selector(reload) userInfo:nil repeats:YES];
    if (self.updated && [[NSDate date] timeIntervalSinceDate:self.updated] > 20) [self reload];
}

- (void)viewWillDisappear:(BOOL)animated
{
    [super viewWillDisappear:animated];
    [self.timer invalidate];
    self.timer = nil;
}

- (void)updateNavButtons
{
    BOOL fav = [TTStore isFavorite:self.stop];
    UIBarButtonItem *favItem = [[UIBarButtonItem alloc] initWithImage:[TTIcons starIconFilled:fav]
                                                                style:UIBarButtonItemStyleBordered
                                                               target:self action:@selector(toggleFavorite)];

    NSString *platTitle = self.selectedTrack.length ? [NSString stringWithFormat:L(@"Plat: %@"), self.selectedTrack] : L(@"Platform");
    UIBarButtonItem *trackItem = [[UIBarButtonItem alloc] initWithTitle:platTitle
                                                                  style:self.selectedTrack.length ? UIBarButtonItemStyleDone : UIBarButtonItemStyleBordered
                                                                 target:self action:@selector(choosePlatform)];

    self.navigationItem.rightBarButtonItems = @[ favItem, trackItem ];
}

- (void)choosePlatform
{
    UIActionSheet *sheet = [[UIActionSheet alloc] initWithTitle:L(@"Filter by platform")
                                                       delegate:self
                                              cancelButtonTitle:nil
                                         destructiveButtonTitle:nil
                                              otherButtonTitles:nil];

    [sheet addButtonWithTitle:L(@"All platforms")];
    for (NSString *t in self.availableTracks) {
        [sheet addButtonWithTitle:[NSString stringWithFormat:L(@"Platform %@"), t]];
    }
    sheet.cancelButtonIndex = [sheet addButtonWithTitle:L(@"Cancel")];
    [sheet showFromTabBar:self.tabBarController.tabBar];
}

- (void)actionSheet:(UIActionSheet *)actionSheet clickedButtonAtIndex:(NSInteger)buttonIndex
{
    if (buttonIndex == actionSheet.cancelButtonIndex) return;
    if (buttonIndex == 0) {
        self.selectedTrack = nil;
    } else {
        NSInteger trackIdx = buttonIndex - 1;
        if (trackIdx >= 0 && trackIdx < (NSInteger)self.availableTracks.count) {
            self.selectedTrack = self.availableTracks[trackIdx];
        }
    }
    [self updateNavButtons];
    [self applyFilter];
}

- (void)toggleFavorite
{
    [TTStore toggleFavorite:self.stop];
    [self updateNavButtons];
}

- (void)reload
{
    if (self.loading) return;
    self.loading = YES;
    __weak TTDeparturesViewController *weakSelf = self;
    self.task = [TTAPI departuresAt:self.stop count:60 date:nil completion:^(NSArray *deps, NSError *error) {
        TTDeparturesViewController *s = weakSelf;
        if (!s) return;
        s.loading = NO;
        TNEndRefresh(s.refresher);
        if (deps) {
            s.allDepartures = deps;
            s.updated = [NSDate date];
            s.errorText = nil;

            // Extract all available platforms/tracks
            NSMutableSet *tracks = [NSMutableSet set];
            for (TTDeparture *d in deps) {
                if (d.track.length) [tracks addObject:d.track];
            }
            s.availableTracks = [tracks.allObjects sortedArrayUsingSelector:@selector(localizedStandardCompare:)];

            [s applyFilter];
        } else {
            s.errorText = error.localizedDescription ?: L(@"Could not load the departures.");
            [s refreshFooter];
            [s.tableView reloadData];
        }
    }];
}

- (void)applyFilter
{
    if (!self.allDepartures) {
        self.departures = nil;
        [self refreshFooter];
        [self.tableView reloadData];
        return;
    }

    NSMutableArray *filtered = [NSMutableArray array];
    for (TTDeparture *d in self.allDepartures) {
        if (self.selectedTrack.length && ![d.track isEqualToString:self.selectedTrack]) {
            continue;
        }
        if (self.selectedMode.length) {
            NSString *dm = [d.mode uppercaseString];
            if ([self.selectedMode isEqualToString:@"RAIL"]) {
                BOOL isRail = ([dm rangeOfString:@"TRAIN"].location != NSNotFound ||
                               [dm rangeOfString:@"RAIL"].location != NSNotFound ||
                               [dm rangeOfString:@"SUBWAY"].location != NSNotFound ||
                               [dm rangeOfString:@"METRO"].location != NSNotFound);
                if (!isRail) continue;
            } else if (![dm isEqualToString:self.selectedMode]) {
                continue;
            }
        }
        [filtered addObject:d];
    }
    self.departures = filtered;
    [self refreshFooter];
    [self.tableView reloadData];
}

- (void)refreshFooter
{
    NSString *text = nil;
    if (self.errorText) text = self.errorText;
    else if (self.updated && !self.departures.count) text = L(@"No departures matching filter.");
    else if (self.updated) text = [NSString stringWithFormat:L(@"Updated %@ · data: Transitous"), TTTimeString(self.updated, self.stop.tz)];
    if (!text) { self.tableView.tableFooterView = [[UIView alloc] initWithFrame:CGRectZero]; return; }
    UILabel *label = [[UILabel alloc] initWithFrame:CGRectMake(0, 0, self.tableView.bounds.size.width, 60)];
    label.text = text;
    label.numberOfLines = 0;
    label.textAlignment = UITextAlignmentCenter;
    label.textColor = self.errorText ? [UIColor colorWithRed:0.8 green:0.1 blue:0.1 alpha:1] : [UIColor grayColor];
    label.backgroundColor = [UIColor clearColor];
    label.font = [UIFont systemFontOfSize:13];
    label.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    self.tableView.tableFooterView = label;
}

#pragma mark - Table View

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section { return self.departures.count; }

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath
{
    static NSString *identifier = @"departure";
    TTRowCell *cell = (TTRowCell *)[tableView dequeueReusableCellWithIdentifier:identifier];
    if (!cell) cell = [[TTRowCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:identifier];
    TTDeparture *d = self.departures[indexPath.row];
    [cell setBadge:d.route color:d.color textColor:d.textColor];
    cell.primaryLabel.text = d.headsign.length ? d.headsign : TTModeName(d.mode);
    NSMutableArray *parts = [NSMutableArray array];
    if (d.track.length) [parts addObject:[NSString stringWithFormat:L(@"Platform %@"), d.track]];
    [parts addObject:TTModeName(d.mode)];
    if (d.agency.length) [parts addObject:d.agency];
    cell.secondaryLabel.text = [parts componentsJoinedByString:@" · "];
    NSInteger delay = [d delayMinutes];
    UIColor *statusColor = nil;
    NSString *status = TTDelayText(delay, d.cancelled, d.realTime, &statusColor);
    [cell setTime:TTTimeString(d.actual, self.stop.tz) struck:d.cancelled status:status statusColor:statusColor];
    cell.accessoryType = d.tripId.length ? UITableViewCellAccessoryDisclosureIndicator : UITableViewCellAccessoryNone;
    cell.selectionStyle = d.tripId.length ? UITableViewCellSelectionStyleBlue : UITableViewCellSelectionStyleNone;
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath
{
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    TTDeparture *d = self.departures[indexPath.row];
    if (!d.tripId.length) return;

    TTTripViewController *vc = [[TTTripViewController alloc] initWithTripId:d.tripId
                                                                      title:d.headsign
                                                                      route:d.route
                                                                      color:d.color
                                                                  textColor:d.textColor];
    [self.navigationController pushViewController:vc animated:YES];
}

@end
