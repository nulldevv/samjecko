#import "OGRightNowViewController.h"
#import "OGProfileViewController.h"
#import "OGChatViewController.h"
#import "OGTheme.h"
#import "OGCommon.h"
#import "OGClient.h"
#import "OGMediaCache.h"
#import "OGModels.h"
#import "TNUtils.h"
#import <QuartzCore/QuartzCore.h>

@interface OGRightNowComposerVC : UIViewController <UITextViewDelegate>
@property (nonatomic, strong) OGRightNowPost *existingPost;
@property (nonatomic, copy) void (^onDone)(void);
@property (nonatomic, strong) UITextView *textView;
@property (nonatomic, strong) UISwitch *hostingSwitch;
@property (nonatomic, strong) UISegmentedControl *locSeg;
@end

@implementation OGRightNowComposerVC

- (void)viewDidLoad
{
    [super viewDidLoad];
    self.title = self.existingPost ? L(@"Edit Right Now") : L(@"New Right Now Post");
    self.view.backgroundColor = [OGTheme obsidianBg];
    if ([self respondsToSelector:@selector(setEdgesForExtendedLayout:)]) {
        [self setValue:@(0) forKey:@"edgesForExtendedLayout"];
    }

    self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemCancel
                                                                                          target:self
                                                                                          action:@selector(onCancel)];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:(self.existingPost ? L(@"Update") : L(@"Publish"))
                                                                              style:UIBarButtonItemStyleDone
                                                                             target:self
                                                                             action:@selector(onSave)];

    CGFloat w = self.view.bounds.size.width;
    UILabel *lbl = [[UILabel alloc] initWithFrame:CGRectMake(14, 12, w - 28, 18)];
    lbl.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    lbl.backgroundColor = [UIColor clearColor];
    lbl.font = [UIFont boldSystemFontOfSize:12.0f];
    lbl.textColor = [OGTheme gold];
    lbl.text = L(@"WHAT ARE YOU LOOKING FOR RIGHT NOW?");
    [self.view addSubview:lbl];

    self.textView = [[UITextView alloc] initWithFrame:CGRectMake(14, 34, w - 28, 108)];
    self.textView.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    self.textView.backgroundColor = [OGTheme cardBg];
    self.textView.textColor = [OGTheme textPrimary];
    self.textView.font = [UIFont systemFontOfSize:15.0f];
    self.textView.layer.cornerRadius = 8.0f;
    self.textView.layer.borderColor = [OGTheme hairline].CGColor;
    self.textView.layer.borderWidth = 1.0f;
    self.textView.text = self.existingPost.text ?: @"";
    [self.view addSubview:self.textView];

    UIView *hostRow = [[UIView alloc] initWithFrame:CGRectMake(14, 154, w - 28, 44)];
    hostRow.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    hostRow.backgroundColor = [OGTheme cardBg];
    hostRow.layer.cornerRadius = 8.0f;
    hostRow.layer.borderColor = [OGTheme hairline].CGColor;
    hostRow.layer.borderWidth = 1.0f;
    [self.view addSubview:hostRow];

    UILabel *hLbl = [[UILabel alloc] initWithFrame:CGRectMake(12, 11, w - 120, 22)];
    hLbl.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    hLbl.backgroundColor = [UIColor clearColor];
    hLbl.textColor = [OGTheme textPrimary];
    hLbl.font = [UIFont systemFontOfSize:15.0f];
    hLbl.text = L(@"Hosting");
    [hostRow addSubview:hLbl];

    self.hostingSwitch = [[UISwitch alloc] initWithFrame:CGRectZero];
    if ([self.hostingSwitch respondsToSelector:@selector(setOnTintColor:)]) self.hostingSwitch.onTintColor = [OGTheme gold];
    self.hostingSwitch.center = CGPointMake(hostRow.bounds.size.width - 42, 22);
    self.hostingSwitch.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
    self.hostingSwitch.on = self.existingPost.hosting;
    [hostRow addSubview:self.hostingSwitch];

    if (!self.existingPost) {
        UILabel *locTitle = [[UILabel alloc] initWithFrame:CGRectMake(14, 210, w - 28, 18)];
        locTitle.backgroundColor = [UIColor clearColor];
        locTitle.font = [UIFont boldSystemFontOfSize:12.0f];
        locTitle.textColor = [OGTheme textSecondary];
        locTitle.text = L(@"LOCATION SHARING");
        [self.view addSubview:locTitle];

        self.locSeg = [[UISegmentedControl alloc] initWithItems:@[L(@"Approx"), L(@"Precise"), L(@"Hidden")]];
        self.locSeg.frame = CGRectMake(14, 232, w - 28, 32);
        self.locSeg.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        self.locSeg.segmentedControlStyle = UISegmentedControlStyleBar;
        self.locSeg.tintColor = [OGTheme gold];
        self.locSeg.selectedSegmentIndex = 0;
        [self.view addSubview:self.locSeg];
    } else {
        UIButton *endBtn = [UIButton buttonWithType:UIButtonTypeCustom];
        endBtn.frame = CGRectMake(14, 214, w - 28, 42);
        endBtn.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        [OGTheme styleDarkButton:endBtn];
        [endBtn setTitleColor:[OGTheme dangerRed] forState:UIControlStateNormal];
        [endBtn setTitle:L(@"End Right Now Post") forState:UIControlStateNormal];
        [endBtn addTarget:self action:@selector(onEndPost) forControlEvents:UIControlEventTouchUpInside];
        [self.view addSubview:endBtn];
    }
}

- (void)onCancel
{
    [self.navigationController dismissViewControllerAnimated:YES completion:nil];
}

- (void)onSave
{
    [self.view endEditing:YES];
    NSString *txt = [self.textView.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (self.existingPost) {
        [[OGClient shared] updateRightNowPostId:self.existingPost.postId text:txt hosting:self.hostingSwitch.on completion:^(NSError *error) {
            if (error) {
                [TNUtils alertWithTitle:L(@"Update Post") message:error.localizedDescription];
                return;
            }
            if (self.onDone) self.onDone();
            [self.navigationController dismissViewControllerAnimated:YES completion:nil];
        }];
        return;
    }

    NSString *shareLoc = @"APPROXIMATE";
    if (self.locSeg.selectedSegmentIndex == 1) shareLoc = @"PRECISE";
    else if (self.locSeg.selectedSegmentIndex == 2) shareLoc = @"NONE";

    [[OGClient shared] createRightNowPostText:txt hosting:self.hostingSwitch.on shareLocation:shareLoc completion:^(OGRightNowPost *post, NSError *error) {
        if (error) {
            [TNUtils alertWithTitle:L(@"Create Post") message:error.localizedDescription];
            return;
        }
        if (self.onDone) self.onDone();
        [self.navigationController dismissViewControllerAnimated:YES completion:nil];
    }];
}

- (void)onEndPost
{
    [[OGClient shared] endRightNowPostId:self.existingPost.postId completion:^(NSError *error) {
        if (error) {
            [TNUtils alertWithTitle:L(@"End Post") message:error.localizedDescription];
            return;
        }
        if (self.onDone) self.onDone();
        [self.navigationController dismissViewControllerAnimated:YES completion:nil];
    }];
}

@end

@interface OGRightNowViewController () <UITableViewDataSource, UITableViewDelegate, UIActionSheetDelegate>
@property (nonatomic, strong) UISegmentedControl *segControl;
@property (nonatomic, strong) UILabel *viewerBanner;
@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) UILabel *emptyLabel;
@property (nonatomic, strong) UIActivityIndicatorView *spinner;
@property (nonatomic, strong) UIView *photoOverlay;
@property (nonatomic, strong) UIImageView *photoOverlayImage;
@property (nonatomic, strong) id refreshControl;

@property (nonatomic, strong) NSArray *posts;
@property (nonatomic, strong) OGRightNowPost *myActivePost;
@property (nonatomic, strong) OGRightNowPost *reportTarget;
@property (nonatomic) NSInteger viewerCount;
@property (nonatomic) BOOL loading;
@end

@implementation OGRightNowViewController

- (void)dealloc
{
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)viewDidLoad
{
    [super viewDidLoad];
    self.title = L(@"Right Now");
    self.view.backgroundColor = [OGTheme obsidianBg];
    if ([self respondsToSelector:@selector(setEdgesForExtendedLayout:)]) {
        [self setValue:@(0) forKey:@"edgesForExtendedLayout"];
    }

    self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:L(@"Post")
                                                                             style:UIBarButtonItemStylePlain
                                                                            target:self
                                                                            action:@selector(onOpenComposer)];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemRefresh
                                                                                           target:self
                                                                                           action:@selector(onReload)];

    CGFloat w = self.view.bounds.size.width;
    UIView *topWrap = [[UIView alloc] initWithFrame:CGRectMake(0, 0, w, 66)];
    topWrap.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    topWrap.backgroundColor = [OGTheme elevatedBg];
    [self.view addSubview:topWrap];

    self.segControl = [[UISegmentedControl alloc] initWithItems:@[L(@"Nearest"), L(@"Newest"), L(@"Hosting")]];
    self.segControl.frame = CGRectMake(12, 7, w - 24, 30);
    self.segControl.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    self.segControl.segmentedControlStyle = UISegmentedControlStyleBar;
    self.segControl.tintColor = [OGTheme gold];
    self.segControl.selectedSegmentIndex = 0;
    [self.segControl addTarget:self action:@selector(onReload) forControlEvents:UIControlEventValueChanged];
    [topWrap addSubview:self.segControl];

    self.viewerBanner = [[UILabel alloc] initWithFrame:CGRectMake(12, 41, w - 24, 20)];
    self.viewerBanner.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    self.viewerBanner.backgroundColor = [UIColor clearColor];
    self.viewerBanner.font = [UIFont systemFontOfSize:11.0f];
    self.viewerBanner.textColor = [OGTheme goldLight];
    [OGTheme setAlignment:UITextAlignmentCenter onLabel:self.viewerBanner];
    self.viewerBanner.text = L(@"Loading Right Now feed...");
    [topWrap addSubview:self.viewerBanner];

    UIView *line = [[UIView alloc] initWithFrame:CGRectMake(0, 65, w, 1)];
    line.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    line.backgroundColor = [OGTheme hairline];
    [topWrap addSubview:line];

    self.tableView = [[UITableView alloc] initWithFrame:CGRectMake(0, 66, w, self.view.bounds.size.height - 66) style:UITableViewStylePlain];
    self.tableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.tableView.dataSource = self;
    self.tableView.delegate = self;
    self.tableView.separatorStyle = UITableViewCellSeparatorStyleNone;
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

    self.emptyLabel = [[UILabel alloc] initWithFrame:CGRectMake(24, 120, w - 48, 50)];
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

    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(onReload) name:OGLocationDidChangeNotification object:nil];
    [self onReload];
}

- (void)onReload
{
    if (self.loading) return;
    self.loading = YES;
    if (!self.posts.count) [self.spinner startAnimating];

    NSString *sort = (self.segControl.selectedSegmentIndex == 1) ? @"NEWEST" : @"DISTANCE";
    BOOL hostingOnly = (self.segControl.selectedSegmentIndex == 2);

    [[OGClient shared] fetchActiveRightNowPostWithCompletion:^(OGRightNowPost *mine, NSError *meErr) {
        self.myActivePost = mine;
        self.navigationItem.leftBarButtonItem.title = mine ? L(@"My Post") : L(@"+ Post");
    }];

    [[OGClient shared] fetchRightNowFeedSort:sort hostingOnly:hostingOnly completion:^(NSArray *posts, NSInteger viewers, NSError *error) {
        self.loading = NO;
        [self.spinner stopAnimating];
        if (self.refreshControl && [self.refreshControl respondsToSelector:@selector(endRefreshing)]) {
            [self.refreshControl performSelector:@selector(endRefreshing)];
        }
        if (error) {
            self.viewerBanner.text = error.localizedDescription;
            if (!self.posts.count) {
                self.emptyLabel.text = error.localizedDescription;
                self.emptyLabel.hidden = NO;
            }
            return;
        }
        self.posts = posts ?: @[];
        self.viewerCount = viewers;
        self.viewerBanner.text = [NSString stringWithFormat:@"%ld %@ • %ld %@",
                                  (long)self.posts.count, L(@"posts"),
                                  (long)viewers, L(@"viewers nearby")];
        self.emptyLabel.hidden = (self.posts.count > 0);
        if (!self.posts.count) self.emptyLabel.text = L(@"No active Right Now posts nearby.");
        [self.tableView reloadData];
    }];
}

- (void)onOpenComposer
{
    OGRightNowComposerVC *vc = [[OGRightNowComposerVC alloc] init];
    vc.existingPost = self.myActivePost;
    vc.onDone = ^{
        [self onReload];
    };
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:vc];
    [OGTheme styleNavigationController:nav];
    [self presentViewController:nav animated:YES completion:nil];
}

- (NSString *)expiryStringForPost:(OGRightNowPost *)p
{
    long long nowMs = (long long)([[NSDate date] timeIntervalSince1970] * 1000.0);
    long long remMin = MAX(0, (p.expirationMs - nowMs) / 60000);
    if (remMin >= 60) return [NSString stringWithFormat:@"%lldh left", remMin / 60];
    return [NSString stringWithFormat:@"%lldm left", remMin];
}

#pragma mark - Table Data Source

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section
{
    return self.posts.count;
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath
{
    OGRightNowPost *p = [self.posts objectAtIndex:indexPath.row];
    CGFloat w = tableView.bounds.size.width - 48.0f;
    CGFloat h = 76.0f;
    if (p.text.length > 0) {
        CGSize sz = [OGTheme measureText:[TNUtils displayText:p.text] font:[UIFont systemFontOfSize:14.0f] width:w];
        h += MAX(20.0f, sz.height) + 8.0f;
    }
    if ([p bestImageURL].length && !p.isDiscreet) {
        h += 140.0f;
    }
    return h + 46.0f;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath
{
    static NSString *cid = @"RNCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:cid];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:cid];
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        cell.backgroundColor = [OGTheme obsidianBg];
        cell.contentView.backgroundColor = [OGTheme obsidianBg];
    }
    for (UIView *sub in cell.contentView.subviews) [sub removeFromSuperview];

    OGRightNowPost *p = [self.posts objectAtIndex:indexPath.row];
    CGFloat cellW = tableView.bounds.size.width;
    CGFloat cardW = cellW - 20.0f;

    UIView *card = [[UIView alloc] initWithFrame:CGRectMake(10, 6, cardW, 120)];
    card.backgroundColor = [OGTheme cardBg];
    card.layer.cornerRadius = 10.0f;
    card.layer.borderColor = p.hosting ? [OGTheme gold].CGColor : [OGTheme hairline].CGColor;
    card.layer.borderWidth = 1.0f;

    UIImageView *av = [[UIImageView alloc] initWithFrame:CGRectMake(12, 12, 46, 46)];
    av.contentMode = UIViewContentModeScaleAspectFill;
    av.clipsToBounds = YES;
    av.layer.cornerRadius = 7.0f;
    av.layer.borderColor = [OGTheme hairline].CGColor;
    av.layer.borderWidth = 1.0f;
    [[OGMediaCache shared] setImageForImageView:av url:[p avatarURL] placeholder:[OGTheme tilePlaceholderImage]];
    [card addSubview:av];

    NSString *title = p.isDiscreet ? L(@"Discreet Member") : (p.displayName.length ? p.displayName : [NSString stringWithFormat:@"ID %lld", p.profileId]);
    UILabel *nameLbl = [[UILabel alloc] initWithFrame:CGRectMake(66, 12, cardW - 140, 20)];
    nameLbl.backgroundColor = [UIColor clearColor];
    nameLbl.font = [UIFont boldSystemFontOfSize:15.0f];
    nameLbl.textColor = [OGTheme textPrimary];
    nameLbl.text = title;
    [card addSubview:nameLbl];

    if (p.hosting) {
        UILabel *hb = [[UILabel alloc] initWithFrame:CGRectMake(cardW - 74, 12, 62, 18)];
        hb.backgroundColor = [OGTheme gold];
        hb.textColor = [UIColor blackColor];
        hb.font = [UIFont boldSystemFontOfSize:10.0f];
        [OGTheme setAlignment:UITextAlignmentCenter onLabel:hb];
        hb.layer.cornerRadius = 4.0f;
        hb.clipsToBounds = YES;
        hb.text = @"HOSTING";
        [card addSubview:hb];
    }

    NSMutableArray *meta = [NSMutableArray array];
    if (p.hasDistance) [meta addObject:[OGTheme formatDistance:p.distanceMeters]];
    if (p.expirationMs > 0) [meta addObject:[self expiryStringForPost:p]];
    if (p.isDiscreet && p.age > 0) [meta addObject:[NSString stringWithFormat:@"%ldy", (long)p.age]];
    NSString *posName = [OGProfile positionName:p.sexualPosition];
    if (p.isDiscreet && posName.length) [meta addObject:posName];
    UILabel *metaLbl = [[UILabel alloc] initWithFrame:CGRectMake(66, 35, cardW - 78, 18)];
    metaLbl.backgroundColor = [UIColor clearColor];
    metaLbl.font = [UIFont systemFontOfSize:12.0f];
    metaLbl.textColor = [OGTheme goldLight];
    metaLbl.text = [meta componentsJoinedByString:@" • "];
    [card addSubview:metaLbl];

    CGFloat y = 66.0f;
    if (p.text.length > 0) {
        NSString *disp = [TNUtils displayText:p.text];
        CGSize sz = [OGTheme measureText:disp font:[UIFont systemFontOfSize:14.0f] width:cardW - 24];
        UILabel *bodyLbl = [[UILabel alloc] initWithFrame:CGRectMake(12, y, cardW - 24, MAX(20.0f, sz.height))];
        bodyLbl.backgroundColor = [UIColor clearColor];
        bodyLbl.font = [UIFont systemFontOfSize:14.0f];
        bodyLbl.textColor = [OGTheme textPrimary];
        bodyLbl.numberOfLines = 0;
        bodyLbl.text = disp;
        [card addSubview:bodyLbl];
        y += bodyLbl.frame.size.height + 8.0f;
    }

    NSString *imgURL = (!p.isDiscreet) ? [p bestImageURL] : nil;
    if (imgURL.length) {
        UIButton *imgBtn = [UIButton buttonWithType:UIButtonTypeCustom];
        imgBtn.frame = CGRectMake(12, y, cardW - 24, 130);
        imgBtn.tag = indexPath.row;
        imgBtn.layer.cornerRadius = 7.0f;
        imgBtn.clipsToBounds = YES;
        [imgBtn addTarget:self action:@selector(onTapPhoto:) forControlEvents:UIControlEventTouchUpInside];
        UIImageView *iv = [[UIImageView alloc] initWithFrame:imgBtn.bounds];
        iv.contentMode = UIViewContentModeScaleAspectFill;
        iv.clipsToBounds = YES;
        [[OGMediaCache shared] setImageForImageView:iv url:imgURL placeholder:[OGTheme tilePlaceholderImage]];
        [imgBtn addSubview:iv];
        [card addSubview:imgBtn];
        y += 140.0f;
    }

    // Bottom buttons strip
    CGFloat bw = (cardW - 36.0f) / 3.0f;
    UIButton *chatBtn = [UIButton buttonWithType:UIButtonTypeCustom];
    chatBtn.frame = CGRectMake(12, y, bw, 32);
    [OGTheme styleGoldButton:chatBtn];
    [chatBtn setTitle:L(@"Chat") forState:UIControlStateNormal];
    chatBtn.enabled = (p.profileId > 0);
    chatBtn.alpha = (p.profileId > 0) ? 1.0f : 0.4f;
    chatBtn.tag = indexPath.row;
    [chatBtn addTarget:self action:@selector(onTapChat:) forControlEvents:UIControlEventTouchUpInside];
    [card addSubview:chatBtn];

    UIButton *profBtn = [UIButton buttonWithType:UIButtonTypeCustom];
    profBtn.frame = CGRectMake(18 + bw, y, bw, 32);
    [OGTheme styleDarkButton:profBtn];
    [profBtn setTitle:L(@"Profile") forState:UIControlStateNormal];
    profBtn.enabled = (p.profileId > 0);
    profBtn.alpha = (p.profileId > 0) ? 1.0f : 0.4f;
    profBtn.tag = indexPath.row;
    [profBtn addTarget:self action:@selector(onTapProfile:) forControlEvents:UIControlEventTouchUpInside];
    [card addSubview:profBtn];

    UIButton *repBtn = [UIButton buttonWithType:UIButtonTypeCustom];
    repBtn.frame = CGRectMake(24 + bw * 2.0f, y, bw, 32);
    [OGTheme styleDarkButton:repBtn];
    [repBtn setTitle:L(@"Report") forState:UIControlStateNormal];
    repBtn.tag = indexPath.row;
    [repBtn addTarget:self action:@selector(onTapReport:) forControlEvents:UIControlEventTouchUpInside];
    [card addSubview:repBtn];

    CGRect cf = card.frame;
    cf.size.height = y + 40.0f;
    card.frame = cf;
    [cell.contentView addSubview:card];
    return cell;
}

- (void)onTapPhoto:(UIButton *)btn
{
    if (btn.tag < 0 || btn.tag >= (NSInteger)self.posts.count) return;
    OGRightNowPost *p = [self.posts objectAtIndex:btn.tag];
    NSString *url = [p bestImageURL];
    if (!url.length) return;
    if (!self.photoOverlay) {
        self.photoOverlay = [[UIView alloc] initWithFrame:self.view.bounds];
        self.photoOverlay.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        self.photoOverlay.backgroundColor = [UIColor colorWithWhite:0 alpha:0.94f];
        self.photoOverlayImage = [[UIImageView alloc] initWithFrame:self.photoOverlay.bounds];
        self.photoOverlayImage.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        self.photoOverlayImage.contentMode = UIViewContentModeScaleAspectFit;
        [self.photoOverlay addSubview:self.photoOverlayImage];
        [self.photoOverlay addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(hideOverlay)]];
    }
    self.photoOverlay.frame = self.view.bounds;
    [self.view addSubview:self.photoOverlay];
    [[OGMediaCache shared] setImageForImageView:self.photoOverlayImage url:url placeholder:[OGTheme tilePlaceholderImage]];
}

- (void)hideOverlay { [self.photoOverlay removeFromSuperview]; }

- (void)onTapChat:(UIButton *)btn
{
    if (btn.tag < 0 || btn.tag >= (NSInteger)self.posts.count) return;
    OGRightNowPost *p = [self.posts objectAtIndex:btn.tag];
    if (p.profileId <= 0) return;
    OGChatViewController *vc = [[OGChatViewController alloc] init];
    vc.peerProfileId = p.profileId;
    vc.peerName = p.displayName;
    vc.conversationId = [OGChatViewController directConversationIdForPeerId:p.profileId];
    [self.navigationController pushViewController:vc animated:YES];
}

- (void)onTapProfile:(UIButton *)btn
{
    if (btn.tag < 0 || btn.tag >= (NSInteger)self.posts.count) return;
    OGRightNowPost *p = [self.posts objectAtIndex:btn.tag];
    if (p.profileId <= 0) return;
    OGProfileViewController *vc = [[OGProfileViewController alloc] init];
    vc.profileId = p.profileId;
    [self.navigationController pushViewController:vc animated:YES];
}

- (void)onTapReport:(UIButton *)btn
{
    if (btn.tag < 0 || btn.tag >= (NSInteger)self.posts.count) return;
    self.reportTarget = [self.posts objectAtIndex:btn.tag];
    UIActionSheet *sheet = [[UIActionSheet alloc] initWithTitle:L(@"Report Post")
                                                       delegate:self
                                              cancelButtonTitle:L(@"Cancel")
                                         destructiveButtonTitle:nil
                                              otherButtonTitles:L(@"Spam"), L(@"Harassment"), L(@"Illegal Content"), L(@"Impersonation"), nil];
    sheet.actionSheetStyle = UIActionSheetStyleBlackTranslucent;
    [sheet showInView:self.view];
}

- (void)actionSheet:(UIActionSheet *)actionSheet clickedButtonAtIndex:(NSInteger)buttonIndex
{
    if (buttonIndex == actionSheet.cancelButtonIndex || !self.reportTarget) return;
    NSArray *reasons = @[@"SPAM", @"HARASSMENT_BULLYING", @"ILLEGAL_ACTIVITY", @"IMPERSONATION"];
    NSString *reason = (buttonIndex >= 0 && buttonIndex < (NSInteger)reasons.count) ? [reasons objectAtIndex:buttonIndex] : @"SPAM";
    [[OGClient shared] reportRightNowPostId:self.reportTarget.postId
                                  profileId:self.reportTarget.profileId
                                     reason:reason
                                    comment:@""
                                 completion:^(NSError *error) {
                                     if (error) [TNUtils alertWithTitle:L(@"Report") message:error.localizedDescription];
                                     else [TNUtils alertWithTitle:L(@"Reported") message:L(@"Thank you for your report.")];
                                 }];
}

@end
