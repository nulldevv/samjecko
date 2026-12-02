#import "TTStopsViewController.h"
#import "TTDeparturesViewController.h"
#import "TTMapViewController.h"
#import "TTAPI.h"
#import "TTStore.h"
#import "TTLocation.h"
#import "TNCommon.h"

@interface TTStopsViewController ()
@property (nonatomic, copy) TTPlacePicked picked;
@property (nonatomic, strong) UISearchBar *searchBar;
@property (nonatomic, copy) NSArray *results;        // TTPlace, for the text in the search bar
@property (nonatomic, copy) NSArray *nearby;
@property (nonatomic, copy) NSArray *favorites;
@property (nonatomic, copy) NSArray *recentHistory;
@property (nonatomic, copy) NSArray *sections;       // @{ @"title": ..., @"rows": ... }
@property (nonatomic, strong) TNHTTPTask *searchTask;
@property (nonatomic, strong) TNHTTPTask *nearbyTask;
@property (nonatomic, strong) CLLocation *nearbyFor;
@property (nonatomic, copy) NSString *message;
@property (nonatomic) BOOL searching;
@property (nonatomic) BOOL loadingResults;
@end

@implementation TTStopsViewController

- (instancetype)init
{
    self = [super initWithStyle:UITableViewStylePlain];
    if (self) self.title = L(@"Stops");
    return self;
}

- (instancetype)initForPicking:(TTPlacePicked)picked
{
    self = [super initWithStyle:UITableViewStylePlain];
    if (self) {
        self.picked = picked;
        self.title = L(@"Choose a place");
    }
    return self;
}

- (void)dealloc
{
    [[NSNotificationCenter defaultCenter] removeObserver:self];
    [NSObject cancelPreviousPerformRequestsWithTarget:self];
    [self.searchTask cancel];
    [self.nearbyTask cancel];
}

- (void)viewDidLoad
{
    [super viewDidLoad];
    self.searchBar = [[UISearchBar alloc] initWithFrame:CGRectMake(0, 0, 320, 44)];
    self.searchBar.delegate = self;
    self.searchBar.placeholder = self.picked ? L(@"Stop or address") : L(@"Search a stop or station");
    self.searchBar.autocapitalizationType = UITextAutocapitalizationTypeNone;
    self.searchBar.autocorrectionType = UITextAutocorrectionTypeNo;
    self.tableView.tableHeaderView = self.searchBar;
    self.tableView.rowHeight = 52;
    self.favorites = [TTStore favorites];
    self.recentHistory = [TTStore recentStops];

    if (!self.picked) {
        UIBarButtonItem *nearBtn = [[UIBarButtonItem alloc] initWithTitle:L(@"Near me")
                                                                    style:UIBarButtonItemStyleBordered
                                                                   target:self action:@selector(locate)];
        UIBarButtonItem *mapBtn = [[UIBarButtonItem alloc] initWithTitle:L(@"Map")
                                                                   style:UIBarButtonItemStyleBordered
                                                                  target:self action:@selector(openMap)];
        self.navigationItem.rightBarButtonItems = @[ mapBtn, nearBtn ];
    }
    NSNotificationCenter *nc = [NSNotificationCenter defaultCenter];
    [nc addObserver:self selector:@selector(locationChanged) name:TTLocationDidChangeNotification object:nil];
    [nc addObserver:self selector:@selector(favoritesChanged) name:TTFavoritesDidChangeNotification object:nil];
    [nc addObserver:self selector:@selector(historyChanged) name:TTHistoryDidChangeNotification object:nil];
    [self rebuild];
}

- (void)viewWillAppear:(BOOL)animated
{
    [super viewWillAppear:animated];
    self.favorites = [TTStore favorites];
    self.recentHistory = [TTStore recentStops];
    [self rebuild];
}

- (void)viewDidAppear:(BOOL)animated
{
    [super viewDidAppear:animated];
    if (![TTLocation shared].location && ![TTLocation shared].locating && ![TTLocation shared].denied) [[TTLocation shared] refresh];
    [self locationChanged];
}

- (void)locate
{
    self.nearbyFor = nil;
    [[TTLocation shared] refresh];
}

- (void)openMap
{
    NSMutableArray *all = [NSMutableArray array];
    if (self.results.count) [all addObjectsFromArray:self.results];
    if (self.nearby.count) [all addObjectsFromArray:self.nearby];
    if (self.favorites.count) [all addObjectsFromArray:self.favorites];
    if (self.recentHistory.count) [all addObjectsFromArray:self.recentHistory];

    NSMutableArray *unique = [NSMutableArray array];
    NSMutableSet *seen = [NSMutableSet set];
    for (TTPlace *p in all) {
        if (![p isKindOfClass:[TTPlace class]]) continue;
        NSString *key = p.stopId ?: p.name;
        if (key && ![seen containsObject:key]) {
            [seen addObject:key];
            [unique addObject:p];
        }
    }

    TTMapViewController *map = [[TTMapViewController alloc] initWithStops:unique title:L(@"Stops Map")];
    [self.navigationController pushViewController:map animated:YES];
}

- (void)favoritesChanged
{
    self.favorites = [TTStore favorites];
    [self rebuild];
}

- (void)historyChanged
{
    self.recentHistory = [TTStore recentStops];
    [self rebuild];
}

#pragma mark - Data

- (void)locationChanged
{
    CLLocation *loc = [TTLocation shared].location;
    if (loc && (!self.nearbyFor || [loc distanceFromLocation:self.nearbyFor] > 150)) {
        self.nearbyFor = loc;
        [self.nearbyTask cancel];
        __weak TTStopsViewController *weakSelf = self;
        self.nearbyTask = [TTAPI stopsNear:loc completion:^(NSArray *places, NSError *error) {
            TTStopsViewController *s = weakSelf;
            if (!s) return;
            if (places) s.nearby = places;
            else s.nearbyFor = nil;     // try again at the next fix
            [s rebuild];
        }];
    }
    [self rebuild];
}

- (void)rebuild
{
    NSMutableArray *sections = [NSMutableArray array];
    NSString *message = nil;
    if (self.searching) {
        if (self.results.count) [sections addObject:@{ @"title": L(@"Results"), @"rows": self.results }];
        else if (self.loadingResults) message = L(@"Searching...");
        else message = self.message ?: L(@"Nothing found.");
    } else {
        TTLocation *location = [TTLocation shared];
        if (self.picked && location.location) {
            [sections addObject:@{ @"title": @"", @"rows": @[ [TTPlace placeWithName:L(@"Current location")
                                                                                 lat:location.location.coordinate.latitude
                                                                                 lon:location.location.coordinate.longitude] ] }];
        }
        if (self.favorites.count) [sections addObject:@{ @"title": L(@"Favorites"), @"rows": self.favorites }];
        if (self.recentHistory.count) [sections addObject:@{ @"title": L(@"Recent"), @"rows": self.recentHistory }];
        if (self.nearby.count) [sections addObject:@{ @"title": L(@"Near you"), @"rows": self.nearby }];
        if (!sections.count || (!self.nearby.count && !self.favorites.count && !self.recentHistory.count)) {
            if (location.denied) message = L(@"Allow location access in Settings to see stops near you, or search for a stop above.");
            else if (location.locating) message = L(@"Finding stops near you...");
            else message = L(@"Search for a stop or station anywhere in the world.");
        }
    }
    self.sections = sections;
    if (message) {
        UILabel *label = [[UILabel alloc] initWithFrame:CGRectMake(0, 0, self.tableView.bounds.size.width, 90)];
        label.text = message;
        label.numberOfLines = 0;
        label.textAlignment = UITextAlignmentCenter;
        label.textColor = [UIColor grayColor];
        label.backgroundColor = [UIColor clearColor];
        label.font = [UIFont systemFontOfSize:15];
        label.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        self.tableView.tableFooterView = label;
    } else {
        self.tableView.tableFooterView = [[UIView alloc] initWithFrame:CGRectZero];
    }
    [self.tableView reloadData];
}

- (void)runSearch
{
    NSString *text = [self.searchBar.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    [self.searchTask cancel];
    if (!text.length) {
        self.searching = NO;
        self.loadingResults = NO;
        self.results = nil;
        [self rebuild];
        return;
    }
    self.searching = YES;
    self.loadingResults = YES;
    self.message = nil;
    [self rebuild];
    __weak TTStopsViewController *weakSelf = self;
    self.searchTask = [TTAPI searchPlaces:text near:[TTLocation shared].location includeAddresses:self.picked != nil
                               completion:^(NSArray *places, NSError *error) {
        TTStopsViewController *s = weakSelf;
        if (!s) return;
        s.loadingResults = NO;
        s.results = places;
        s.message = places ? nil : (error.localizedDescription ?: L(@"Could not search."));
        [s rebuild];
    }];
}

- (void)searchForText:(NSString *)text
{
    self.searchBar.text = text;
    [self runSearch];
}

- (void)openFirstResult
{
    if (self.results.count) {
        [self tableView:self.tableView didSelectRowAtIndexPath:[NSIndexPath indexPathForRow:0 inSection:0]];
    }
}

#pragma mark - Search bar

- (void)searchBar:(UISearchBar *)searchBar textDidChange:(NSString *)searchText
{
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(runSearch) object:nil];
    if (!searchText.length) { [self runSearch]; return; }
    [self performSelector:@selector(runSearch) withObject:nil afterDelay:0.4];
}

- (void)searchBarSearchButtonClicked:(UISearchBar *)searchBar
{
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(runSearch) object:nil];
    [searchBar resignFirstResponder];
    [self runSearch];
}

#pragma mark - Table

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView { return self.sections.count; }

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section
{
    return [[[self.sections objectAtIndex:section] objectForKey:@"rows"] count];
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section
{
    NSString *title = [[self.sections objectAtIndex:section] objectForKey:@"title"];
    return title.length ? title : nil;
}

- (TTPlace *)placeAtIndexPath:(NSIndexPath *)indexPath
{
    return [[[self.sections objectAtIndex:indexPath.section] objectForKey:@"rows"] objectAtIndex:indexPath.row];
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath
{
    static NSString *identifier = @"place";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:identifier];
    if (!cell) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:identifier];
    TTPlace *p = [self placeAtIndexPath:indexPath];
    cell.textLabel.text = p.name;
    NSMutableArray *parts = [NSMutableArray array];
    if (p.isStop && [p modesText].length) [parts addObject:[p modesText]];
    if (p.area.length) [parts addObject:p.area];
    if (p.distance > 0) [parts addObject:TTDistanceString(p.distance)];
    if (!p.isStop && !p.area.length && p.lat != 0 && !parts.count) [parts addObject:L(@"Location")];
    cell.detailTextLabel.text = [parts componentsJoinedByString:@" · "];
    cell.detailTextLabel.textColor = [UIColor grayColor];
    cell.accessoryType = self.picked ? UITableViewCellAccessoryNone : UITableViewCellAccessoryDisclosureIndicator;
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath
{
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    TTPlace *p = [self placeAtIndexPath:indexPath];
    [self.searchBar resignFirstResponder];

    // Save to recents
    [TTStore addRecentStop:p];

    if (self.picked) {
        TTPlacePicked block = self.picked;
        [self.navigationController popViewControllerAnimated:YES];
        block(p);
        return;
    }
    if (!p.isStop) return;
    [self.navigationController pushViewController:[[TTDeparturesViewController alloc] initWithStop:p] animated:YES];
}

- (BOOL)tableView:(UITableView *)tableView canEditRowAtIndexPath:(NSIndexPath *)indexPath
{
    NSString *title = [[self.sections objectAtIndex:indexPath.section] objectForKey:@"title"];
    return !self.searching && ([title isEqualToString:L(@"Favorites")] || [title isEqualToString:L(@"Recent")]);
}

- (void)tableView:(UITableView *)tableView commitEditingStyle:(UITableViewCellEditingStyle)editingStyle forRowAtIndexPath:(NSIndexPath *)indexPath
{
    if (editingStyle != UITableViewCellEditingStyleDelete) return;
    NSString *title = [[self.sections objectAtIndex:indexPath.section] objectForKey:@"title"];
    if ([title isEqualToString:L(@"Favorites")]) {
        [TTStore toggleFavorite:[self placeAtIndexPath:indexPath]];
    } else if ([title isEqualToString:L(@"Recent")]) {
        [TTStore clearRecentStops];
    }
}

@end
