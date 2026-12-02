#import "TTPlannerViewController.h"
#import "TTStopsViewController.h"
#import "TTResultsViewController.h"
#import "TTAPI.h"
#import "TTStore.h"
#import "TTLocation.h"
#import "TNCommon.h"
#import "TNUtils.h"

typedef NS_ENUM(NSInteger, TTPlannerSection) {
    TTSectionPlaces = 0,
    TTSectionWhen,
    TTSectionRecentJourneys,
    TTSectionSearch,
    TTSectionCount
};

@interface TTPlannerViewController ()
@property (nonatomic, strong) TTPlace *from;
@property (nonatomic, strong) TTPlace *to;
@property (nonatomic) BOOL leaveNow;
@property (nonatomic) BOOL arriveBy;
@property (nonatomic, strong) UIDatePicker *picker;
@property (nonatomic, strong) UISegmentedControl *modeControl;
@property (nonatomic, strong) UISwitch *nowSwitch;
@property (nonatomic, strong) TNHTTPTask *task;
@property (nonatomic, strong) UIActivityIndicatorView *spinner;
@property (nonatomic) BOOL searching;
@property (nonatomic, copy) NSArray *recentJourneys;
@end

@implementation TTPlannerViewController

- (instancetype)init
{
    self = [super initWithStyle:UITableViewStyleGrouped];
    if (self) {
        self.title = L(@"Journey");
        self.leaveNow = YES;
    }
    return self;
}

- (void)dealloc { [self.task cancel]; }

- (BOOL)canBecomeFirstResponder
{
    return YES;
}

- (void)viewDidLoad
{
    [super viewDidLoad];
    self.picker = [[UIDatePicker alloc] initWithFrame:CGRectMake(0, 0, 320, 216)];
    self.picker.datePickerMode = UIDatePickerModeDateAndTime;
    self.picker.date = [NSDate date];
    self.modeControl = [[UISegmentedControl alloc] initWithItems:@[ L(@"Depart at"), L(@"Arrive by") ]];
    self.modeControl.segmentedControlStyle = UISegmentedControlStyleBar;
    self.modeControl.selectedSegmentIndex = 0;
    [self.modeControl addTarget:self action:@selector(modeChanged) forControlEvents:UIControlEventValueChanged];
    self.nowSwitch = [[UISwitch alloc] init];
    self.nowSwitch.on = YES;
    [self.nowSwitch addTarget:self action:@selector(nowChanged) forControlEvents:UIControlEventValueChanged];
    self.spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleWhite];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:L(@"Swap") style:UIBarButtonItemStyleBordered
                                                                             target:self action:@selector(swap)];
    self.recentJourneys = [TTStore recentJourneys];
}

- (void)viewWillAppear:(BOOL)animated
{
    [super viewWillAppear:animated];
    self.recentJourneys = [TTStore recentJourneys];
    [self.tableView reloadData];
}

- (void)viewDidAppear:(BOOL)animated
{
    [super viewDidAppear:animated];
    [self becomeFirstResponder];
    if (![TTLocation shared].location && ![TTLocation shared].denied && ![TTLocation shared].locating) [[TTLocation shared] refresh];
}

- (void)viewWillDisappear:(BOOL)animated
{
    [super viewWillDisappear:animated];
    [self resignFirstResponder];
}

- (void)motionEnded:(UIEventSubtype)motion withEvent:(UIEvent *)event
{
    if (motion == UIEventSubtypeMotionShake) {
        [self swap];
    }
}

- (void)swap
{
    TTPlace *t = self.from;
    self.from = self.to;
    self.to = t;
    [self.tableView reloadData];
}

- (void)nowChanged
{
    self.leaveNow = self.nowSwitch.on;
    if (!self.leaveNow) self.picker.date = [NSDate date];
    [self.tableView reloadData];
}

- (void)modeChanged { self.arriveBy = self.modeControl.selectedSegmentIndex == 1; }

#pragma mark - Search

- (void)planFromPlace:(TTPlace *)from toPlace:(TTPlace *)to
{
    self.from = from;
    self.to = to;
    [self.tableView reloadData];
    [self search];
}

- (void)search
{
    if (self.searching) return;
    if (!self.from || !self.to) {
        [TNUtils alertWithTitle:L(@"Journey") message:L(@"Please choose a starting point and a destination.")];
        return;
    }
    self.searching = YES;
    [self.tableView reloadData];

    // Record in recent journeys
    [TTStore addRecentJourneyFrom:self.from to:self.to];
    self.recentJourneys = [TTStore recentJourneys];

    TTPlace *from = self.from;
    TTPlace *to = self.to;
    NSDate *date = self.leaveNow ? nil : self.picker.date;
    BOOL arrive = self.arriveBy;

    __weak TTPlannerViewController *weakSelf = self;
    self.task = [TTAPI planFrom:from to:to date:date arriveBy:arrive completion:^(NSArray *itineraries, NSError *error) {
        TTPlannerViewController *s = weakSelf;
        if (!s) return;
        s.searching = NO;
        [s.tableView reloadData];
        if (!itineraries) {
            [TNUtils alertWithTitle:L(@"Journey") message:error.localizedDescription ?: L(@"Could not plan the journey.")];
            return;
        }
        if (!itineraries.count) {
            [TNUtils alertWithTitle:L(@"Journey") message:L(@"No connection found for this time. Try another time or place.")];
            return;
        }
        [s.navigationController pushViewController:[[TTResultsViewController alloc] initWithItineraries:itineraries from:from to:to]
                                          animated:YES];
    }];
}

- (void)pickPlaceForFrom:(BOOL)isFrom
{
    __weak TTPlannerViewController *weakSelf = self;
    TTStopsViewController *picker = [[TTStopsViewController alloc] initForPicking:^(TTPlace *place) {
        TTPlannerViewController *s = weakSelf;
        if (isFrom) s.from = place; else s.to = place;
        [s.tableView reloadData];
    }];
    picker.title = isFrom ? L(@"From") : L(@"To");
    [self.navigationController pushViewController:picker animated:YES];
}

#pragma mark - Table View

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView { return TTSectionCount; }

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section
{
    if (section == TTSectionPlaces) return 2;
    if (section == TTSectionWhen) return self.leaveNow ? 1 : 3;
    if (section == TTSectionRecentJourneys) return MIN((NSInteger)self.recentJourneys.count, 4);
    return 1;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section
{
    if (section == TTSectionRecentJourneys && self.recentJourneys.count) {
        return L(@"Recent routes");
    }
    return nil;
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath
{
    if (indexPath.section == TTSectionWhen && indexPath.row == 2) return 216;
    return 44;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath
{
    NSString *identifier = [NSString stringWithFormat:@"c%ld-%ld", (long)indexPath.section, (long)indexPath.row];
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:identifier];
    if (!cell) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:identifier];
    cell.accessoryType = UITableViewCellAccessoryNone;
    cell.accessoryView = nil;
    cell.selectionStyle = UITableViewCellSelectionStyleBlue;
    cell.textLabel.textAlignment = UITextAlignmentLeft;
    cell.textLabel.textColor = [UIColor blackColor];
    cell.detailTextLabel.text = nil;
    for (UIView *v in [cell.contentView.subviews copy]) {
        if (v == self.picker || v == self.modeControl) [v removeFromSuperview];
    }

    if (indexPath.section == TTSectionPlaces) {
        BOOL isFrom = indexPath.row == 0;
        TTPlace *p = isFrom ? self.from : self.to;
        cell.textLabel.text = isFrom ? L(@"From") : L(@"To");
        cell.detailTextLabel.text = p.name ?: L(@"Choose...");
        cell.detailTextLabel.textColor = p ? [UIColor colorWithRed:0.22 green:0.33 blue:0.53 alpha:1] : [UIColor grayColor];
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    } else if (indexPath.section == TTSectionWhen) {
        if (indexPath.row == 0) {
            cell.textLabel.text = L(@"Leave now");
            cell.accessoryView = self.nowSwitch;
            cell.selectionStyle = UITableViewCellSelectionStyleNone;
        } else if (indexPath.row == 1) {
            cell.textLabel.text = nil;
            self.modeControl.frame = CGRectMake(10, 6, cell.contentView.bounds.size.width - 20, 32);
            self.modeControl.autoresizingMask = UIViewAutoresizingFlexibleWidth;
            [cell.contentView addSubview:self.modeControl];
            cell.selectionStyle = UITableViewCellSelectionStyleNone;
        } else {
            cell.textLabel.text = nil;
            self.picker.frame = CGRectMake(0, 0, cell.contentView.bounds.size.width, 216);
            self.picker.autoresizingMask = UIViewAutoresizingFlexibleWidth;
            [cell.contentView addSubview:self.picker];
            cell.selectionStyle = UITableViewCellSelectionStyleNone;
        }
    } else if (indexPath.section == TTSectionRecentJourneys) {
        NSDictionary *pair = self.recentJourneys[indexPath.row];
        NSDictionary *f = pair[@"from"];
        NSDictionary *t = pair[@"to"];
        cell.textLabel.text = [NSString stringWithFormat:@"%@ → %@", f[@"name"], t[@"name"]];
        cell.textLabel.font = [UIFont systemFontOfSize:14];
        cell.textLabel.textColor = [UIColor colorWithRed:0.2 green:0.3 blue:0.4 alpha:1];
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    } else {
        if (self.searching) {
            cell.textLabel.text = L(@"Planning journey...");
            cell.textLabel.textAlignment = UITextAlignmentCenter;
            cell.textLabel.textColor = [UIColor grayColor];
            [self.spinner startAnimating];
            cell.accessoryView = self.spinner;
            cell.selectionStyle = UITableViewCellSelectionStyleNone;
        } else {
            cell.textLabel.text = L(@"Find journeys");
            cell.textLabel.textAlignment = UITextAlignmentCenter;
            cell.textLabel.textColor = [UIColor colorWithRed:0.18 green:0.35 blue:0.62 alpha:1];
            cell.selectionStyle = UITableViewCellSelectionStyleBlue;
        }
    }
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath
{
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.section == TTSectionPlaces) {
        [self pickPlaceForFrom:indexPath.row == 0];
    } else if (indexPath.section == TTSectionRecentJourneys) {
        NSDictionary *pair = self.recentJourneys[indexPath.row];
        self.from = [TTPlace placeFromStored:pair[@"from"]];
        self.to = [TTPlace placeFromStored:pair[@"to"]];
        [self.tableView reloadData];
    } else if (indexPath.section == TTSectionSearch) {
        [self search];
    }
}

@end
