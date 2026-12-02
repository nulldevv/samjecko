#import "OGInboxViewController.h"
#import "OGChatViewController.h"
#import "OGProfileViewController.h"
#import "OGTheme.h"
#import "OGCommon.h"
#import "OGClient.h"
#import "OGMediaCache.h"
#import "OGModels.h"
#import "TNUtils.h"
#import <QuartzCore/QuartzCore.h>

@interface OGInboxViewController () <UITableViewDataSource, UITableViewDelegate, UIActionSheetDelegate>
@property (nonatomic, strong) UISegmentedControl *filterControl;
@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) UILabel *emptyLabel;
@property (nonatomic, strong) UIActivityIndicatorView *spinner;
@property (nonatomic, strong) id refreshControl;

@property (nonatomic, strong) NSMutableArray *allConversations;
@property (nonatomic, strong) NSMutableArray *filteredConversations;
@property (nonatomic, copy) NSString *nextPageKey;
@property (nonatomic) BOOL loading;
@property (nonatomic, strong) OGConversation *sheetConversation;
@end

@implementation OGInboxViewController

- (void)dealloc
{
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)viewDidLoad
{
    [super viewDidLoad];
    self.title = L(@"Messages");
    self.view.backgroundColor = [OGTheme obsidianBg];
    if ([self respondsToSelector:@selector(setEdgesForExtendedLayout:)]) {
        [self setValue:@(0) forKey:@"edgesForExtendedLayout"];
    }

    self.allConversations = [NSMutableArray array];
    self.filteredConversations = [NSMutableArray array];
    self.tableView.allowsMultipleSelectionDuringEditing = YES;

    self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:L(@"Edit")
                                                                             style:UIBarButtonItemStylePlain
                                                                            target:self
                                                                            action:@selector(onToggleEdit)];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemRefresh
                                                                                           target:self
                                                                                           action:@selector(onReload)];

    CGFloat w = self.view.bounds.size.width;
    UIView *segWrap = [[UIView alloc] initWithFrame:CGRectMake(0, 0, w, 44)];
    segWrap.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    segWrap.backgroundColor = [OGTheme elevatedBg];
    [self.view addSubview:segWrap];

    self.filterControl = [[UISegmentedControl alloc] initWithItems:@[L(@"All"), L(@"Unread"), L(@"Online"), L(@"Favs")]];
    self.filterControl.frame = CGRectMake(12, 7, w - 24, 30);
    self.filterControl.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    self.filterControl.segmentedControlStyle = UISegmentedControlStyleBar;
    self.filterControl.tintColor = [OGTheme gold];
    self.filterControl.selectedSegmentIndex = 0;
    [self.filterControl addTarget:self action:@selector(applyFilter) forControlEvents:UIControlEventValueChanged];
    [segWrap addSubview:self.filterControl];

    UIView *line = [[UIView alloc] initWithFrame:CGRectMake(0, 43, w, 1)];
    line.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    line.backgroundColor = [OGTheme hairline];
    [segWrap addSubview:line];

    self.tableView = [[UITableView alloc] initWithFrame:CGRectMake(0, 44, w, self.view.bounds.size.height - 44) style:UITableViewStylePlain];
    self.tableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.tableView.dataSource = self;
    self.tableView.delegate = self;
    self.tableView.allowsMultipleSelectionDuringEditing = YES;
    [OGTheme styleTableView:self.tableView];
    [self.view addSubview:self.tableView];

    UILongPressGestureRecognizer *lp = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(onLongPress:)];
    [self.tableView addGestureRecognizer:lp];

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
    self.spinner.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin;
    self.spinner.hidesWhenStopped = YES;
    [self.view addSubview:self.spinner];

    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(onReload) name:OGInboxNeedsRefreshNotification object:nil];
    [self onReload];
}

- (void)viewWillAppear:(BOOL)animated
{
    [super viewWillAppear:animated];
    [self applyFilter];
}

- (void)onReload
{
    if (self.loading) return;
    self.loading = YES;
    if (!self.allConversations.count) [self.spinner startAnimating];

    [[OGClient shared] fetchInboxPage:0 completion:^(NSArray *conversations, NSString *nextPageKey, NSError *error) {
        self.loading = NO;
        [self.spinner stopAnimating];
        if (self.refreshControl && [self.refreshControl respondsToSelector:@selector(endRefreshing)]) {
            [self.refreshControl performSelector:@selector(endRefreshing)];
        }
        if (error) {
            if (!self.allConversations.count) {
                self.emptyLabel.text = error.localizedDescription;
                self.emptyLabel.hidden = NO;
            }
            return;
        }
        [self.allConversations removeAllObjects];
        if (conversations.count) [self.allConversations addObjectsFromArray:conversations];
        self.nextPageKey = nextPageKey;
        [self applyFilter];
    }];
}

- (void)applyFilter
{
    [self.filteredConversations removeAllObjects];
    NSInteger mode = self.filterControl.selectedSegmentIndex;
    NSInteger unreadTotal = 0;

    for (OGConversation *c in self.allConversations) {
        unreadTotal += MAX(0, c.unreadCount);
        if (mode == 1 && c.unreadCount <= 0) continue;
        if (mode == 2 && ![c isParticipantOnline]) continue;
        if (mode == 3 && !c.favorite) continue;
        [self.filteredConversations addObject:c];
    }

    // Sort pinned first, then most recent activity
    [self.filteredConversations sortUsingComparator:^NSComparisonResult(OGConversation *a, OGConversation *b) {
        if (a.pinned != b.pinned) return a.pinned ? NSOrderedAscending : NSOrderedDescending;
        if (a.lastActivityTimestampMs > b.lastActivityTimestampMs) return NSOrderedAscending;
        if (a.lastActivityTimestampMs < b.lastActivityTimestampMs) return NSOrderedDescending;
        return NSOrderedSame;
    }];

    self.navigationController.tabBarItem.badgeValue = unreadTotal > 0 ? [NSString stringWithFormat:@"%ld", (long)unreadTotal] : nil;
    self.emptyLabel.hidden = (self.filteredConversations.count > 0);
    if (!self.filteredConversations.count) self.emptyLabel.text = L(@"No conversations yet.");
    [self.tableView reloadData];
}

#pragma mark - Table DataSource

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section
{
    return self.filteredConversations.count;
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath
{
    return 68.0f;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath
{
    static NSString *cid = @"InboxCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:cid];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:cid];
        cell.backgroundColor = [OGTheme obsidianBg];
        cell.selectedBackgroundView = [[UIView alloc] initWithFrame:cell.bounds];
        cell.selectedBackgroundView.backgroundColor = [OGTheme cardBg];

        UIImageView *av = [[UIImageView alloc] initWithFrame:CGRectMake(10, 9, 50, 50)];
        av.tag = 101;
        av.contentMode = UIViewContentModeScaleAspectFill;
        av.clipsToBounds = YES;
        av.layer.cornerRadius = 7.0f;
        av.layer.borderColor = [OGTheme hairline].CGColor;
        av.layer.borderWidth = 1.0f;
        [cell.contentView addSubview:av];

        UIView *dot = [[UIView alloc] initWithFrame:CGRectMake(49, 48, 12, 12)];
        dot.tag = 102;
        dot.layer.cornerRadius = 6.0f;
        dot.layer.borderColor = [OGTheme obsidianBg].CGColor;
        dot.layer.borderWidth = 1.5f;
        [cell.contentView addSubview:dot];

        UILabel *nameLbl = [[UILabel alloc] initWithFrame:CGRectMake(70, 10, 180, 20)];
        nameLbl.tag = 103;
        nameLbl.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        nameLbl.backgroundColor = [UIColor clearColor];
        nameLbl.font = [UIFont boldSystemFontOfSize:15.0f];
        nameLbl.textColor = [OGTheme textPrimary];
        [cell.contentView addSubview:nameLbl];

        UILabel *timeLbl = [[UILabel alloc] initWithFrame:CGRectMake(252, 11, 58, 16)];
        timeLbl.tag = 104;
        timeLbl.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
        timeLbl.backgroundColor = [UIColor clearColor];
        timeLbl.font = [UIFont systemFontOfSize:11.0f];
        timeLbl.textColor = [OGTheme textSecondary];
        [OGTheme setAlignment:UITextAlignmentRight onLabel:timeLbl];
        [cell.contentView addSubview:timeLbl];

        UILabel *prevLbl = [[UILabel alloc] initWithFrame:CGRectMake(70, 34, 200, 22)];
        prevLbl.tag = 105;
        prevLbl.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        prevLbl.backgroundColor = [UIColor clearColor];
        prevLbl.font = [UIFont systemFontOfSize:13.0f];
        prevLbl.textColor = [OGTheme textSecondary];
        [cell.contentView addSubview:prevLbl];

        UILabel *badge = [[UILabel alloc] initWithFrame:CGRectMake(282, 34, 26, 20)];
        badge.tag = 106;
        badge.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
        badge.backgroundColor = [OGTheme gold];
        badge.textColor = [UIColor blackColor];
        badge.font = [UIFont boldSystemFontOfSize:11.0f];
        [OGTheme setAlignment:UITextAlignmentCenter onLabel:badge];
        badge.layer.cornerRadius = 10.0f;
        badge.clipsToBounds = YES;
        [cell.contentView addSubview:badge];
    }

    OGConversation *c = [self.filteredConversations objectAtIndex:indexPath.row];
    UIImageView *av = (UIImageView *)[cell.contentView viewWithTag:101];
    UIView *dot = [cell.contentView viewWithTag:102];
    UILabel *nameLbl = (UILabel *)[cell.contentView viewWithTag:103];
    UILabel *timeLbl = (UILabel *)[cell.contentView viewWithTag:104];
    UILabel *prevLbl = (UILabel *)[cell.contentView viewWithTag:105];
    UILabel *badge = (UILabel *)[cell.contentView viewWithTag:106];

    [[OGMediaCache shared] setImageForImageView:av url:[c avatarURL] placeholder:[OGTheme tilePlaceholderImage]];
    BOOL online = [c isParticipantOnline];
    dot.hidden = !online;
    dot.backgroundColor = [OGTheme onlineGreen];

    NSString *prefix = c.pinned ? @"[Pinned] " : (c.muted ? @"[Muted] " : @"");
    nameLbl.text = [NSString stringWithFormat:@"%@%@", prefix, c.name.length ? c.name : [NSString stringWithFormat:@"ID %lld", c.participantId]];
    timeLbl.text = [OGTheme formatRelativeMs:c.lastActivityTimestampMs];
    prevLbl.text = c.previewText.length ? [TNUtils displayText:c.previewText] : (c.hasDistance ? [OGTheme formatDistance:c.distanceMeters] : @"");

    if (c.unreadCount > 0) {
        badge.hidden = NO;
        badge.text = [NSString stringWithFormat:@"%ld", (long)c.unreadCount];
        prevLbl.textColor = [OGTheme goldLight];
    } else {
        badge.hidden = YES;
        prevLbl.textColor = [OGTheme textSecondary];
    }
    return cell;
}

- (void)onToggleEdit
{
    BOOL next = !self.tableView.editing;
    [self.tableView setEditing:next animated:YES];
    self.navigationItem.leftBarButtonItem.title = next ? L(@"Done") : L(@"Edit");
    if (next) {
        self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:L(@"Delete")
                                                                                  style:UIBarButtonItemStyleDone
                                                                                 target:self
                                                                                 action:@selector(onBulkDelete)];
    } else {
        self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemRefresh
                                                                                               target:self
                                                                                               action:@selector(onReload)];
    }
}

- (void)onBulkDelete
{
    NSArray *sel = [self.tableView indexPathsForSelectedRows];
    if (!sel.count) {
        [self onToggleEdit];
        return;
    }
    NSMutableArray *targets = [NSMutableArray array];
    for (NSIndexPath *ip in sel) {
        if (ip.row < (NSInteger)self.filteredConversations.count) {
            [targets addObject:[self.filteredConversations objectAtIndex:ip.row]];
        }
    }
    for (OGConversation *c in targets) {
        [[OGClient shared] deleteConversationId:c.conversationId completion:^(NSError *error) {
            if (!error) {
                [self.allConversations removeObject:c];
                [self applyFilter];
            }
        }];
    }
    [self onToggleEdit];
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath
{
    if (tableView.editing) return;
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    OGConversation *c = [self.filteredConversations objectAtIndex:indexPath.row];
    c.unreadCount = 0;
    [self applyFilter];

    OGChatViewController *vc = [[OGChatViewController alloc] init];
    vc.conversationId = c.conversationId;
    vc.peerProfileId = c.participantId;
    vc.peerName = c.name;
    [self.navigationController pushViewController:vc animated:YES];
}

- (BOOL)tableView:(UITableView *)tableView canEditRowAtIndexPath:(NSIndexPath *)indexPath
{
    return YES;
}

- (void)tableView:(UITableView *)tableView commitEditingStyle:(UITableViewCellEditingStyle)editingStyle forRowAtIndexPath:(NSIndexPath *)indexPath
{
    if (editingStyle == UITableViewCellEditingStyleDelete) {
        OGConversation *c = [self.filteredConversations objectAtIndex:indexPath.row];
        [[OGClient shared] deleteConversationId:c.conversationId completion:^(NSError *error) {
            if (!error) {
                [self.allConversations removeObject:c];
                [self applyFilter];
            } else {
                [TNUtils alertWithTitle:L(@"Delete") message:error.localizedDescription];
            }
        }];
    }
}

#pragma mark - Long Press Actions

- (void)onLongPress:(UILongPressGestureRecognizer *)gr
{
    if (gr.state != UIGestureRecognizerStateBegan) return;
    CGPoint pt = [gr locationInView:self.tableView];
    NSIndexPath *ip = [self.tableView indexPathForRowAtPoint:pt];
    if (!ip || ip.row >= (NSInteger)self.filteredConversations.count) return;

    self.sheetConversation = [self.filteredConversations objectAtIndex:ip.row];
    UIActionSheet *sheet = [[UIActionSheet alloc] initWithTitle:self.sheetConversation.name ?: L(@"Conversation")
                                                       delegate:self
                                              cancelButtonTitle:L(@"Cancel")
                                         destructiveButtonTitle:L(@"Delete Conversation")
                                              otherButtonTitles:
                            (self.sheetConversation.pinned ? L(@"Unpin") : L(@"Pin to Top")),
                            (self.sheetConversation.muted ? L(@"Unmute") : L(@"Mute Notifications")),
                            L(@"View Profile"), nil];
    sheet.actionSheetStyle = UIActionSheetStyleBlackTranslucent;
    [sheet showInView:self.view];
}

- (void)actionSheet:(UIActionSheet *)actionSheet clickedButtonAtIndex:(NSInteger)buttonIndex
{
    OGConversation *c = self.sheetConversation;
    if (!c || buttonIndex == actionSheet.cancelButtonIndex) return;

    if (buttonIndex == actionSheet.destructiveButtonIndex) {
        [[OGClient shared] deleteConversationId:c.conversationId completion:^(NSError *error) {
            if (!error) {
                [self.allConversations removeObject:c];
                [self applyFilter];
            }
        }];
    } else if (buttonIndex == 1) {
        BOOL next = !c.pinned;
        [[OGClient shared] setConversationId:c.conversationId pinned:next completion:^(NSError *error) {
            if (!error) {
                c.pinned = next;
                [self applyFilter];
            }
        }];
    } else if (buttonIndex == 2) {
        BOOL next = !c.muted;
        [[OGClient shared] setConversationId:c.conversationId muted:next completion:^(NSError *error) {
            if (!error) {
                c.muted = next;
                [self applyFilter];
            }
        }];
    } else if (buttonIndex == 3 && c.participantId > 0) {
        OGProfileViewController *vc = [[OGProfileViewController alloc] init];
        vc.profileId = c.participantId;
        [self.navigationController pushViewController:vc animated:YES];
    }
}

@end
