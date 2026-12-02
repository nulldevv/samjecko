#import "OGInterestViewController.h"
#import "OGProfileViewController.h"
#import "OGTheme.h"
#import "OGCommon.h"
#import "OGClient.h"
#import "OGMediaCache.h"
#import "OGModels.h"
#import <QuartzCore/QuartzCore.h>

@interface OGInterestViewController () <UITableViewDataSource, UITableViewDelegate>
@property (nonatomic, strong) UISegmentedControl *segControl;
@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) UILabel *emptyLabel;
@property (nonatomic, strong) UIActivityIndicatorView *spinner;
@property (nonatomic, strong) id refreshControl;

@property (nonatomic, strong) NSArray *taps;
@property (nonatomic, strong) NSArray *viewers;
@property (nonatomic) BOOL loading;
@end

@implementation OGInterestViewController

- (void)viewDidLoad
{
    [super viewDidLoad];
    self.title = L(@"Interest");
    self.view.backgroundColor = [OGTheme obsidianBg];
    if ([self respondsToSelector:@selector(setEdgesForExtendedLayout:)]) {
        [self setValue:@(0) forKey:@"edgesForExtendedLayout"];
    }

    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemRefresh
                                                                                           target:self
                                                                                           action:@selector(onReload)];

    CGFloat w = self.view.bounds.size.width;
    UIView *segWrap = [[UIView alloc] initWithFrame:CGRectMake(0, 0, w, 44)];
    segWrap.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    segWrap.backgroundColor = [OGTheme elevatedBg];
    [self.view addSubview:segWrap];

    self.segControl = [[UISegmentedControl alloc] initWithItems:@[L(@"Taps Received"), L(@"Viewed Me")]];
    self.segControl.frame = CGRectMake(12, 7, w - 24, 30);
    self.segControl.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    self.segControl.segmentedControlStyle = UISegmentedControlStyleBar;
    self.segControl.tintColor = [OGTheme gold];
    self.segControl.selectedSegmentIndex = 0;
    [self.segControl addTarget:self action:@selector(onTabChanged) forControlEvents:UIControlEventValueChanged];
    [segWrap addSubview:self.segControl];

    UIView *line = [[UIView alloc] initWithFrame:CGRectMake(0, 43, w, 1)];
    line.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    line.backgroundColor = [OGTheme hairline];
    [segWrap addSubview:line];

    self.tableView = [[UITableView alloc] initWithFrame:CGRectMake(0, 44, w, self.view.bounds.size.height - 44) style:UITableViewStylePlain];
    self.tableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.tableView.dataSource = self;
    self.tableView.delegate = self;
    [OGTheme styleTableView:self.tableView];
    [self.view addSubview:self.tableView];

    Class rcCls = NSClassFromString(@"UIRefreshControl");
    if (rcCls) {
        id rc = [[rcCls alloc] init];
        [rc addTarget:self action:@selector(onReload) forControlEvents:UIControlEventValueChanged];
        [rc setValue:[OGTheme gold] forKey:@"tintColor"];
        [self.tableView addSubview:(UIView *)rc];
        self.refreshControl = rc;
    }

    self.emptyLabel = [[UILabel alloc] initWithFrame:CGRectMake(24, 100, w - 48, 50)];
    self.emptyLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    self.emptyLabel.backgroundColor = [UIColor clearColor];
    [OGTheme setAlignment:UITextAlignmentCenter onLabel:self.emptyLabel];
    self.emptyLabel.font = [UIFont systemFontOfSize:14.0f];
    self.emptyLabel.textColor = [OGTheme textSecondary];
    self.emptyLabel.numberOfLines = 0;
    self.emptyLabel.hidden = YES;
    [self.tableView addSubview:self.emptyLabel];

    self.spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleWhite];
    self.spinner.center = CGPointMake(w * 0.5f, self.view.bounds.size.height * 0.45f);
    self.spinner.hidesWhenStopped = YES;
    [self.view addSubview:self.spinner];

    [self onReload];
}

- (void)onTabChanged
{
    [self refreshEmptyState];
    [self.tableView reloadData];
    [self onReload];
}

- (NSArray *)currentList
{
    return (self.segControl.selectedSegmentIndex == 0) ? self.taps : self.viewers;
}

- (void)refreshEmptyState
{
    NSArray *arr = [self currentList];
    self.emptyLabel.hidden = (arr.count > 0);
    if (!arr.count) {
        self.emptyLabel.text = (self.segControl.selectedSegmentIndex == 0) ? L(@"No received taps yet.") : L(@"No recent profile views.");
    }
}

- (void)onReload
{
    if (self.loading) return;
    self.loading = YES;
    NSInteger idx = self.segControl.selectedSegmentIndex;
    if (![self currentList].count) [self.spinner startAnimating];

    void (^finish)(NSArray *, NSError *) = ^(NSArray *items, NSError *error) {
        self.loading = NO;
        [self.spinner stopAnimating];
        if (self.refreshControl && [self.refreshControl respondsToSelector:@selector(endRefreshing)]) {
            [self.refreshControl performSelector:@selector(endRefreshing)];
        }
        if (error) {
            if (![self currentList].count) {
                self.emptyLabel.text = error.localizedDescription;
                self.emptyLabel.hidden = NO;
            }
            return;
        }
        if (idx == 0) self.taps = items;
        else self.viewers = items;
        [self refreshEmptyState];
        [self.tableView reloadData];
    };

    if (idx == 0) {
        [[OGClient shared] fetchReceivedTapsWithCompletion:finish];
    } else {
        [[OGClient shared] fetchViewedMeWithCompletion:finish];
    }
}

- (NSString *)tapLabelForType:(NSInteger)tt mutual:(BOOL)mutual
{
    NSString *base = L(@"Friendly");
    if (tt == 1) base = L(@"Hot");
    else if (tt == 2) base = L(@"Looking");
    return mutual ? [NSString stringWithFormat:@"%@ • Mutual", base] : base;
}

#pragma mark - Table DataSource

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section
{
    return [self currentList].count;
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath
{
    return 66.0f;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath
{
    static NSString *cid = @"InterestCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:cid];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:cid];
        cell.backgroundColor = [OGTheme obsidianBg];
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        cell.selectedBackgroundView = [[UIView alloc] initWithFrame:cell.bounds];
        cell.selectedBackgroundView.backgroundColor = [OGTheme cardBg];

        UIImageView *av = [[UIImageView alloc] initWithFrame:CGRectMake(10, 8, 50, 50)];
        av.tag = 201;
        av.contentMode = UIViewContentModeScaleAspectFill;
        av.clipsToBounds = YES;
        av.layer.cornerRadius = 7.0f;
        av.layer.borderColor = [OGTheme hairline].CGColor;
        av.layer.borderWidth = 1.0f;
        [cell.contentView addSubview:av];

        UIView *dot = [[UIView alloc] initWithFrame:CGRectMake(49, 47, 12, 12)];
        dot.tag = 202;
        dot.layer.cornerRadius = 6.0f;
        dot.layer.borderColor = [OGTheme obsidianBg].CGColor;
        dot.layer.borderWidth = 1.5f;
        [cell.contentView addSubview:dot];

        UILabel *nameLbl = [[UILabel alloc] initWithFrame:CGRectMake(70, 10, 190, 20)];
        nameLbl.tag = 203;
        nameLbl.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        nameLbl.backgroundColor = [UIColor clearColor];
        nameLbl.font = [UIFont boldSystemFontOfSize:15.0f];
        nameLbl.textColor = [OGTheme textPrimary];
        [cell.contentView addSubview:nameLbl];

        UILabel *subLbl = [[UILabel alloc] initWithFrame:CGRectMake(70, 34, 210, 18)];
        subLbl.tag = 204;
        subLbl.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        subLbl.backgroundColor = [UIColor clearColor];
        subLbl.font = [UIFont systemFontOfSize:12.0f];
        subLbl.textColor = [OGTheme goldLight];
        [cell.contentView addSubview:subLbl];
    }

    OGTapItem *it = [[self currentList] objectAtIndex:indexPath.row];
    UIImageView *av = (UIImageView *)[cell.contentView viewWithTag:201];
    UIView *dot = [cell.contentView viewWithTag:202];
    UILabel *nameLbl = (UILabel *)[cell.contentView viewWithTag:203];
    UILabel *subLbl = (UILabel *)[cell.contentView viewWithTag:204];

    [[OGMediaCache shared] setImageForImageView:av url:[it avatarURL] placeholder:[OGTheme tilePlaceholderImage]];
    dot.hidden = !it.isOnline;
    dot.backgroundColor = [OGTheme onlineGreen];

    nameLbl.text = it.displayName.length ? it.displayName : [NSString stringWithFormat:@"ID %lld", it.profileId];
    NSMutableArray *parts = [NSMutableArray array];
    if (!it.isViewedItem) [parts addObject:[self tapLabelForType:it.tapType mutual:it.isMutual]];
    else [parts addObject:L(@"Viewed Profile")];
    if (it.hasDistance) [parts addObject:[OGTheme formatDistance:it.distanceMeters]];
    if (it.timestampMs > 0) [parts addObject:[OGTheme formatRelativeMs:it.timestampMs]];
    subLbl.text = [parts componentsJoinedByString:@" • "];
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath
{
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    OGTapItem *it = [[self currentList] objectAtIndex:indexPath.row];
    OGProfileViewController *vc = [[OGProfileViewController alloc] init];
    vc.profileId = it.profileId;
    [self.navigationController pushViewController:vc animated:YES];
}

@end
