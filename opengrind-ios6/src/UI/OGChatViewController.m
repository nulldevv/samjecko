#import "OGChatViewController.h"
#import "OGProfileViewController.h"
#import "OGTheme.h"
#import "OGCommon.h"
#import "OGAuth.h"
#import "OGClient.h"
#import "OGMediaCache.h"
#import "TNSettings.h"
#import "TNUtils.h"
#import <QuartzCore/QuartzCore.h>

@interface OGChatDrawerPickerVC : UITableViewController
@property (nonatomic, copy) void (^onPick)(OGDrawerMedia *item);
@property (nonatomic, strong) NSMutableArray *items;
@end

@implementation OGChatDrawerPickerVC

- (void)viewDidLoad
{
    [super viewDidLoad];
    self.title = L(@"Previous Uploads");
    [OGTheme styleTableView:self.tableView];
    if ([self respondsToSelector:@selector(setEdgesForExtendedLayout:)]) {
        [self setValue:@(0) forKey:@"edgesForExtendedLayout"];
    }
    self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemCancel
                                                                                          target:self
                                                                                          action:@selector(onCancel)];
    self.items = [NSMutableArray array];
    [[OGClient shared] fetchChatDrawerMediaWithCompletion:^(NSArray *drawerItems, NSError *error) {
        if (error) {
            [TNUtils alertWithTitle:L(@"Drawer") message:error.localizedDescription];
            return;
        }
        [self.items removeAllObjects];
        if (drawerItems.count) [self.items addObjectsFromArray:drawerItems];
        [self.tableView reloadData];
    }];
}

- (void)onCancel { [self.navigationController dismissViewControllerAnimated:YES completion:nil]; }

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section { return self.items.count; }
- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath { return 72.0f; }

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath
{
    static NSString *cid = @"DrawerCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:cid];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:cid];
        cell.backgroundColor = [OGTheme cardBg];
        UIImageView *iv = [[UIImageView alloc] initWithFrame:CGRectMake(10, 8, 56, 56)];
        iv.tag = 501;
        iv.contentMode = UIViewContentModeScaleAspectFill;
        iv.clipsToBounds = YES;
        iv.layer.cornerRadius = 6.0f;
        [cell.contentView addSubview:iv];

        UILabel *lbl = [[UILabel alloc] initWithFrame:CGRectMake(76, 14, 220, 44)];
        lbl.tag = 502;
        lbl.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        lbl.backgroundColor = [UIColor clearColor];
        lbl.textColor = [OGTheme textPrimary];
        lbl.font = [UIFont systemFontOfSize:13.0f];
        lbl.numberOfLines = 2;
        [cell.contentView addSubview:lbl];
    }
    OGDrawerMedia *dm = [self.items objectAtIndex:indexPath.row];
    UIImageView *iv = (UIImageView *)[cell.contentView viewWithTag:501];
    UILabel *lbl = (UILabel *)[cell.contentView viewWithTag:502];
    [[OGMediaCache shared] setImageForImageView:iv url:dm.url placeholder:[OGTheme tilePlaceholderImage]];
    lbl.text = [NSString stringWithFormat:@"Media #%lld\n%@", dm.mediaId, [OGTheme formatRelativeMs:dm.createdTs]];
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath
{
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    OGDrawerMedia *dm = [self.items objectAtIndex:indexPath.row];
    [self.navigationController dismissViewControllerAnimated:YES completion:^{
        if (self.onPick) self.onPick(dm);
    }];
}

- (BOOL)tableView:(UITableView *)tableView canEditRowAtIndexPath:(NSIndexPath *)indexPath { return YES; }

- (void)tableView:(UITableView *)tableView commitEditingStyle:(UITableViewCellEditingStyle)editingStyle forRowAtIndexPath:(NSIndexPath *)indexPath
{
    if (editingStyle == UITableViewCellEditingStyleDelete) {
        OGDrawerMedia *dm = [self.items objectAtIndex:indexPath.row];
        [[OGClient shared] deleteChatDrawerMediaId:dm.mediaId completion:^(NSError *error) {
            if (!error) {
                [self.items removeObject:dm];
                [self.tableView reloadData];
            }
        }];
    }
}

@end

@interface OGChatGiphyPickerVC : UIViewController <UITableViewDataSource, UITableViewDelegate, UISearchBarDelegate>
@property (nonatomic, copy) void (^onPick)(OGGiphyItem *item);
@property (nonatomic, strong) UISearchBar *searchBar;
@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) NSArray *gifs;
@end

@implementation OGChatGiphyPickerVC

- (void)viewDidLoad
{
    [super viewDidLoad];
    self.title = L(@"GIFs (GIPHY)");
    self.view.backgroundColor = [OGTheme obsidianBg];
    if ([self respondsToSelector:@selector(setEdgesForExtendedLayout:)]) {
        [self setValue:@(0) forKey:@"edgesForExtendedLayout"];
    }
    self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemCancel
                                                                                          target:self
                                                                                          action:@selector(onCancel)];

    CGFloat w = self.view.bounds.size.width;
    self.searchBar = [[UISearchBar alloc] initWithFrame:CGRectMake(0, 0, w, 44)];
    self.searchBar.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    self.searchBar.barStyle = UIBarStyleBlack;
    self.searchBar.placeholder = L(@"Search GIPHY...");
    self.searchBar.delegate = self;
    [self.view addSubview:self.searchBar];

    self.tableView = [[UITableView alloc] initWithFrame:CGRectMake(0, 44, w, self.view.bounds.size.height - 44) style:UITableViewStylePlain];
    self.tableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.tableView.dataSource = self;
    self.tableView.delegate = self;
    [OGTheme styleTableView:self.tableView];
    [self.view addSubview:self.tableView];

    [[OGClient shared] fetchTrendingGifsOffset:0 completion:^(NSArray *gifs, NSError *error) {
        self.gifs = gifs ?: @[];
        [self.tableView reloadData];
    }];
}

- (void)onCancel { [self.navigationController dismissViewControllerAnimated:YES completion:nil]; }

- (void)searchBarSearchButtonClicked:(UISearchBar *)searchBar
{
    [searchBar resignFirstResponder];
    [[OGClient shared] searchGifsQuery:searchBar.text offset:0 completion:^(NSArray *gifs, NSError *error) {
        self.gifs = gifs ?: @[];
        [self.tableView reloadData];
    }];
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section { return self.gifs.count; }
- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath { return 84.0f; }

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath
{
    static NSString *cid = @"GifCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:cid];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:cid];
        cell.backgroundColor = [OGTheme cardBg];
        UIImageView *iv = [[UIImageView alloc] initWithFrame:CGRectMake(10, 6, 96, 72)];
        iv.tag = 601;
        iv.contentMode = UIViewContentModeScaleAspectFill;
        iv.clipsToBounds = YES;
        iv.layer.cornerRadius = 6.0f;
        [cell.contentView addSubview:iv];

        UILabel *lbl = [[UILabel alloc] initWithFrame:CGRectMake(116, 12, 190, 60)];
        lbl.tag = 602;
        lbl.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        lbl.backgroundColor = [UIColor clearColor];
        lbl.textColor = [OGTheme textPrimary];
        lbl.font = [UIFont systemFontOfSize:13.0f];
        lbl.numberOfLines = 3;
        [cell.contentView addSubview:lbl];
    }
    OGGiphyItem *g = [self.gifs objectAtIndex:indexPath.row];
    UIImageView *iv = (UIImageView *)[cell.contentView viewWithTag:601];
    UILabel *lbl = (UILabel *)[cell.contentView viewWithTag:602];
    [[OGMediaCache shared] setImageForImageView:iv url:(g.stillUrl.length ? g.stillUrl : g.tileUrl) placeholder:[OGTheme tilePlaceholderImage]];
    lbl.text = g.title.length ? g.title : g.gifId;
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath
{
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    OGGiphyItem *g = [self.gifs objectAtIndex:indexPath.row];
    [self.navigationController dismissViewControllerAnimated:YES completion:^{
        if (self.onPick) self.onPick(g);
    }];
}

@end

@interface OGChatViewController () <UITableViewDataSource, UITableViewDelegate, UITextFieldDelegate, UIActionSheetDelegate, UIImagePickerControllerDelegate, UINavigationControllerDelegate>
@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) UIView *replyBar;
@property (nonatomic, strong) UILabel *replyBarLabel;
@property (nonatomic, strong) UIView *inputBar;
@property (nonatomic, strong) UITextField *inputField;
@property (nonatomic, strong) UIButton *sendBtn;
@property (nonatomic, strong) UIButton *attachBtn;
@property (nonatomic, strong) UILabel *statusBanner;
@property (nonatomic, strong) UIView *photoOverlay;
@property (nonatomic, strong) UIImageView *photoOverlayImage;

@property (nonatomic, strong) NSMutableArray *messages;
@property (nonatomic, strong) NSArray *myAlbums;
@property (nonatomic, copy) NSString *nextPageKey;
@property (nonatomic, strong) OGMessage *replyingTo;
@property (nonatomic, strong) OGMessage *actionMessage;
@property (nonatomic) NSInteger activeSheetKind; // 1 = message long-press, 2 = attach, 3 = react, 4 = share album
@property (nonatomic) BOOL pendingExpiringPhoto;
@property (nonatomic) NSTimeInterval lastTypingSent;
@property (nonatomic) CGFloat keyboardHeight;
@property (nonatomic) BOOL loading;
@end

@implementation OGChatViewController

+ (NSString *)directConversationIdForPeerId:(long long)peerId
{
    if ([TNSettings demoMode]) {
        return [NSString stringWithFormat:@"demo-%lld", peerId];
    }
    long long myId = [[OGAuth shared].profileId longLongValue];
    if (myId <= 0) return [NSString stringWithFormat:@"%lld", peerId];
    long long a = MIN(myId, peerId);
    long long b = MAX(myId, peerId);
    return [NSString stringWithFormat:@"%lld:%lld", a, b];
}

- (void)dealloc
{
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)viewDidLoad
{
    [super viewDidLoad];
    self.view.backgroundColor = [OGTheme obsidianBg];
    if ([self respondsToSelector:@selector(setEdgesForExtendedLayout:)]) {
        [self setValue:@(0) forKey:@"edgesForExtendedLayout"];
    }

    if (!self.conversationId.length && self.peerProfileId > 0) {
        self.conversationId = [OGChatViewController directConversationIdForPeerId:self.peerProfileId];
    }

    self.title = self.peerName.length ? self.peerName : (self.peerProfile.displayName.length ? self.peerProfile.displayName : L(@"Chat"));
    self.messages = [NSMutableArray array];

    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:L(@"Profile")
                                                                              style:UIBarButtonItemStylePlain
                                                                             target:self
                                                                             action:@selector(onOpenProfile)];

    [self buildUI];

    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(onKeyboardWillChange:) name:UIKeyboardWillShowNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(onKeyboardWillHide:) name:UIKeyboardWillHideNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(onWebSocketEvent:) name:OGWebSocketEventNotification object:nil];

    [self loadInitialMessages];
}

- (void)buildUI
{
    CGFloat w = self.view.bounds.size.width;
    CGFloat h = self.view.bounds.size.height;

    self.statusBanner = [[UILabel alloc] initWithFrame:CGRectMake(0, 0, w, 20)];
    self.statusBanner.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    self.statusBanner.backgroundColor = [OGTheme elevatedBg];
    [OGTheme setAlignment:UITextAlignmentCenter onLabel:self.statusBanner];
    self.statusBanner.font = [UIFont italicSystemFontOfSize:11.0f];
    self.statusBanner.textColor = [OGTheme goldLight];
    self.statusBanner.hidden = YES;
    [self.view addSubview:self.statusBanner];

    self.tableView = [[UITableView alloc] initWithFrame:CGRectMake(0, 0, w, h - 50) style:UITableViewStylePlain];
    self.tableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.tableView.dataSource = self;
    self.tableView.delegate = self;
    self.tableView.separatorStyle = UITableViewCellSeparatorStyleNone;
    [OGTheme styleTableView:self.tableView];
    [self.view addSubview:self.tableView];

    UITapGestureRecognizer *tapTbl = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(dismissKeyboard)];
    tapTbl.cancelsTouchesInView = NO;
    [self.tableView addGestureRecognizer:tapTbl];

    UILongPressGestureRecognizer *lp = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(onLongPressCell:)];
    [self.tableView addGestureRecognizer:lp];

    // Reply bar (hidden until replying)
    self.replyBar = [[UIView alloc] initWithFrame:CGRectMake(0, h - 82, w, 32)];
    self.replyBar.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleTopMargin;
    self.replyBar.backgroundColor = [OGTheme cardBg];
    self.replyBar.hidden = YES;
    [self.view addSubview:self.replyBar];

    self.replyBarLabel = [[UILabel alloc] initWithFrame:CGRectMake(12, 4, w - 50, 24)];
    self.replyBarLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    self.replyBarLabel.backgroundColor = [UIColor clearColor];
    self.replyBarLabel.font = [UIFont systemFontOfSize:12.0f];
    self.replyBarLabel.textColor = [OGTheme goldLight];
    [self.replyBar addSubview:self.replyBarLabel];

    UIButton *cancelReply = [UIButton buttonWithType:UIButtonTypeCustom];
    cancelReply.frame = CGRectMake(w - 34, 4, 24, 24);
    cancelReply.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
    [cancelReply setTitle:@"✕" forState:UIControlStateNormal];
    [cancelReply setTitleColor:[OGTheme textSecondary] forState:UIControlStateNormal];
    [cancelReply addTarget:self action:@selector(onCancelReply) forControlEvents:UIControlEventTouchUpInside];
    [self.replyBar addSubview:cancelReply];

    // Input bar
    self.inputBar = [[UIView alloc] initWithFrame:CGRectMake(0, h - 50, w, 50)];
    self.inputBar.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleTopMargin;
    self.inputBar.backgroundColor = [OGTheme elevatedBg];
    [self.view addSubview:self.inputBar];

    UIView *topLine = [[UIView alloc] initWithFrame:CGRectMake(0, 0, w, 1)];
    topLine.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    topLine.backgroundColor = [OGTheme hairline];
    [self.inputBar addSubview:topLine];

    self.attachBtn = [UIButton buttonWithType:UIButtonTypeCustom];
    self.attachBtn.frame = CGRectMake(8, 8, 34, 34);
    [OGTheme styleDarkButton:self.attachBtn];
    [self.attachBtn setTitle:@"+" forState:UIControlStateNormal];
    self.attachBtn.titleLabel.font = [UIFont boldSystemFontOfSize:20.0f];
    [self.attachBtn addTarget:self action:@selector(onAttach) forControlEvents:UIControlEventTouchUpInside];
    [self.inputBar addSubview:self.attachBtn];

    self.inputField = [[UITextField alloc] initWithFrame:CGRectMake(48, 8, w - 120, 34)];
    self.inputField.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    self.inputField.backgroundColor = [OGTheme obsidianBg];
    self.inputField.textColor = [OGTheme textPrimary];
    self.inputField.font = [UIFont systemFontOfSize:14.0f];
    self.inputField.borderStyle = UITextBorderStyleRoundedRect;
    self.inputField.layer.borderColor = [OGTheme hairline].CGColor;
    self.inputField.layer.borderWidth = 1.0f;
    self.inputField.layer.cornerRadius = 7.0f;
    self.inputField.returnKeyType = UIReturnKeySend;
    self.inputField.placeholder = L(@"Message...");
    self.inputField.delegate = self;
    [self.inputField addTarget:self action:@selector(onInputEditingChanged) forControlEvents:UIControlEventEditingChanged];
    [self.inputBar addSubview:self.inputField];

    self.sendBtn = [UIButton buttonWithType:UIButtonTypeCustom];
    self.sendBtn.frame = CGRectMake(w - 66, 8, 58, 34);
    self.sendBtn.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
    [OGTheme styleGoldButton:self.sendBtn];
    [self.sendBtn setTitle:L(@"Send") forState:UIControlStateNormal];
    [self.sendBtn addTarget:self action:@selector(onSendText) forControlEvents:UIControlEventTouchUpInside];
    [self.inputBar addSubview:self.sendBtn];
}

- (void)layoutBars
{
    CGFloat w = self.view.bounds.size.width;
    CGFloat h = self.view.bounds.size.height;
    CGFloat replyH = self.replyBar.hidden ? 0.0f : 32.0f;
    CGFloat inputY = h - self.keyboardHeight - 50.0f;
    self.inputBar.frame = CGRectMake(0, inputY, w, 50.0f);
    self.replyBar.frame = CGRectMake(0, inputY - replyH, w, 32.0f);
    CGFloat topY = self.statusBanner.hidden ? 0.0f : 20.0f;
    self.tableView.frame = CGRectMake(0, topY, w, inputY - replyH - topY);
}

- (void)dismissKeyboard
{
    [self.view endEditing:YES];
}

- (void)onKeyboardWillChange:(NSNotification *)n
{
    CGRect kb = [[n.userInfo objectForKey:UIKeyboardFrameEndUserInfoKey] CGRectValue];
    kb = [self.view convertRect:kb fromView:nil];
    CGFloat overlap = MAX(0.0f, CGRectGetMaxY(self.view.bounds) - kb.origin.y);
    self.keyboardHeight = overlap;
    [UIView animateWithDuration:0.25 animations:^{
        [self layoutBars];
    }];
    [self scrollToBottomAnimated:YES];
}

- (void)onKeyboardWillHide:(NSNotification *)n
{
    self.keyboardHeight = 0.0f;
    [UIView animateWithDuration:0.25 animations:^{
        [self layoutBars];
    }];
}

#pragma mark - Loading & WebSocket

- (void)loadInitialMessages
{
    if (self.loading || !self.conversationId.length) return;
    self.loading = YES;
    [[OGClient shared] fetchMessagesForConversationId:self.conversationId pageKey:nil completion:^(NSArray *msgs, OGProfile *peerProfile, NSString *nextKey, NSError *error) {
        self.loading = NO;
        if (peerProfile) {
            self.peerProfile = peerProfile;
            if (!self.peerProfileId) self.peerProfileId = peerProfile.profileId;
            if (peerProfile.displayName.length) self.title = peerProfile.displayName;
        }
        if (error) {
            return;
        }
        [self.messages removeAllObjects];
        if (msgs.count) [self.messages addObjectsFromArray:msgs];
        self.nextPageKey = nextKey;
        [self.tableView reloadData];
        [self scrollToBottomAnimated:NO];

        OGMessage *lastMsg = [self.messages lastObject];
        if (lastMsg.messageId.length) {
            [[OGClient shared] markConversationRead:self.conversationId upToMessageId:lastMsg.messageId];
        }
    }];
}

- (void)scrollToBottomAnimated:(BOOL)animated
{
    if (self.messages.count == 0) return;
    NSIndexPath *ip = [NSIndexPath indexPathForRow:self.messages.count - 1 inSection:0];
    [self.tableView scrollToRowAtIndexPath:ip atScrollPosition:UITableViewScrollPositionBottom animated:animated];
}

- (void)onWebSocketEvent:(NSNotification *)n
{
    NSDictionary *evt = n.userInfo;
    NSString *type = OGStr([evt objectForKey:@"type"]);
    NSDictionary *payload = OGDict([evt objectForKey:@"payload"]);
    if (!payload) return;

    if ([type rangeOfString:@"typing"].location != NSNotFound) {
        long long sid = OGInt([payload objectForKey:@"senderId"]);
        if (sid == self.peerProfileId) {
            self.statusBanner.text = [NSString stringWithFormat:@"%@ %@", self.title, L(@"is typing...")];
            self.statusBanner.hidden = NO;
            [self layoutBars];
            [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(hideTypingBanner) object:nil];
            [self performSelector:@selector(hideTypingBanner) withObject:nil afterDelay:4.0];
        }
        return;
    }

    if ([type rangeOfString:@"message"].location != NSNotFound) {
        OGMessage *incoming = [OGMessage fromDict:payload];
        if (!incoming) return;
        BOOL matches = (incoming.conversationId.length && [incoming.conversationId isEqualToString:self.conversationId])
                    || (incoming.senderId == self.peerProfileId);
        if (!matches) return;

        for (OGMessage *existing in self.messages) {
            if ([existing.messageId isEqualToString:incoming.messageId]) return;
        }
        [self.messages addObject:incoming];
        [self.tableView reloadData];
        [self scrollToBottomAnimated:YES];
        [[OGClient shared] markConversationRead:self.conversationId upToMessageId:incoming.messageId];
    }
}

- (void)hideTypingBanner
{
    self.statusBanner.hidden = YES;
    [self layoutBars];
}

#pragma mark - Sending

- (void)onInputEditingChanged
{
    NSTimeInterval now = [[NSDate date] timeIntervalSince1970];
    if (now - self.lastTypingSent > 3.0) {
        self.lastTypingSent = now;
        [[OGClient shared] sendTypingStatusToProfileId:self.peerProfileId];
    }
}

- (BOOL)textFieldShouldReturn:(UITextField *)textField
{
    [self onSendText];
    return NO;
}

- (void)onSendText
{
    NSString *txt = [self.inputField.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (!txt.length || self.peerProfileId <= 0) return;

    NSDictionary *replyPreview = nil;
    NSString *replyId = nil;
    if (self.replyingTo) {
        replyId = self.replyingTo.messageId;
        replyPreview = @{@"text": [self.replyingTo displaySummary]};
    }
    self.inputField.text = @"";
    [self onCancelReply];

    [[OGClient shared] sendMessageType:@"Text"
                       targetProfileId:self.peerProfileId
                                  body:@{@"text": txt}
                      replyToMessageId:replyId
                          replyPreview:replyPreview
                            completion:^(OGMessage *message, NSError *error) {
                                if (error) {
                                    [TNUtils alertWithTitle:L(@"Send Failed") message:error.localizedDescription];
                                    return;
                                }
                                if (message) {
                                    [self.messages addObject:message];
                                    [self.tableView reloadData];
                                    [self scrollToBottomAnimated:YES];
                                }
                            }];
}

- (void)onCancelReply
{
    self.replyingTo = nil;
    self.replyBar.hidden = YES;
    [self layoutBars];
}

- (void)onAttach
{
    [self dismissKeyboard];
    self.activeSheetKind = 2;
    UIActionSheet *sheet = [[UIActionSheet alloc] initWithTitle:L(@"Send Attachment")
                                                       delegate:self
                                              cancelButtonTitle:L(@"Cancel")
                                         destructiveButtonTitle:nil
                                              otherButtonTitles:
                            L(@"Send Photo"),
                            L(@"Send Expiring Photo (1 View)"),
                            L(@"Previous Uploads Drawer"),
                            L(@"Share My Album"),
                            L(@"Send GIF (GIPHY)"),
                            L(@"Send Current Location"), nil];
    sheet.actionSheetStyle = UIActionSheetStyleBlackTranslucent;
    [sheet showInView:self.view];
}

- (void)onOpenProfile
{
    if (self.peerProfileId <= 0) return;
    OGProfileViewController *vc = [[OGProfileViewController alloc] init];
    vc.profile = self.peerProfile;
    vc.profileId = self.peerProfileId;
    [self.navigationController pushViewController:vc animated:YES];
}

#pragma mark - Photo Picker

- (void)openPhotoPicker
{
    if (![UIImagePickerController isSourceTypeAvailable:UIImagePickerControllerSourceTypePhotoLibrary]) {
        [TNUtils alertWithTitle:L(@"Photos") message:L(@"Photo library is unavailable on this device.")];
        return;
    }
    UIImagePickerController *picker = [[UIImagePickerController alloc] init];
    picker.sourceType = UIImagePickerControllerSourceTypePhotoLibrary;
    picker.delegate = self;
    [self presentViewController:picker animated:YES completion:nil];
}

- (void)imagePickerController:(UIImagePickerController *)picker didFinishPickingMediaWithInfo:(NSDictionary *)info
{
    UIImage *img = [info objectForKey:UIImagePickerControllerOriginalImage];
    [picker dismissViewControllerAnimated:YES completion:nil];
    if (!img) return;

    CGFloat maxDim = 1080.0f;
    CGSize sz = img.size;
    if (sz.width > maxDim || sz.height > maxDim) {
        CGFloat ratio = MIN(maxDim / sz.width, maxDim / sz.height);
        CGSize dst = CGSizeMake(floorf(sz.width * ratio), floorf(sz.height * ratio));
        UIGraphicsBeginImageContextWithOptions(dst, YES, 1.0f);
        [img drawInRect:CGRectMake(0, 0, dst.width, dst.height)];
        img = UIGraphicsGetImageFromCurrentImageContext();
        UIGraphicsEndImageContext();
    }
    NSData *jpeg = UIImageJPEGRepresentation(img, 0.82f);
    if (!jpeg.length) return;

    [[OGClient shared] uploadChatPhotoData:jpeg completion:^(NSString *mediaId, NSString *mediaHash, NSString *url, NSError *error) {
        if (error) {
            [TNUtils alertWithTitle:L(@"Photo Upload") message:error.localizedDescription];
            return;
        }
        NSMutableDictionary *body = [NSMutableDictionary dictionary];
        if (mediaId.length) {
            long long midNum = [mediaId longLongValue];
            [body setObject:(midNum > 0 ? @(midNum) : mediaId) forKey:@"mediaId"];
        }
        if ([TNSettings demoMode]) {
            if (mediaHash.length) [body setObject:mediaHash forKey:@"mediaHash"];
            if (url.length) [body setObject:url forKey:@"url"];
        }
        NSString *msgType = @"Image";
        if (self.pendingExpiringPhoto) {
            msgType = @"ExpiringImage";
            [body setObject:@YES forKey:@"expiring"];
        }
        [[OGClient shared] sendMessageType:msgType targetProfileId:self.peerProfileId body:body replyToMessageId:nil replyPreview:nil completion:^(OGMessage *message, NSError *sendErr) {
            if (sendErr) {
                [TNUtils alertWithTitle:L(@"Send Photo") message:sendErr.localizedDescription];
            } else if (message) {
                [self.messages addObject:message];
                [self.tableView reloadData];
                [self scrollToBottomAnimated:YES];
            }
        }];
    }];
}

- (void)imagePickerControllerDidCancel:(UIImagePickerController *)picker
{
    [picker dismissViewControllerAnimated:YES completion:nil];
}

#pragma mark - Table DataSource & Bubbles

- (BOOL)isMessageOutgoing:(OGMessage *)m
{
    long long myId = [[OGAuth shared].profileId longLongValue];
    if (myId <= 0 && [TNSettings demoMode]) myId = 9990001;
    return (myId > 0 && m.senderId == myId);
}

- (CGFloat)bubbleHeightForMessage:(OGMessage *)m maxWidth:(CGFloat)maxW
{
    if (m.unsent) return 44.0f;
    CGFloat innerW = MIN(236.0f, maxW * 0.72f) - 20.0f;
    CGFloat h = 16.0f; // top + bottom padding
    if (m.replyPreview) h += 20.0f;
    BOOL hasImg = ([m imageMediaURL].length > 0);
    if (hasImg) {
        h += 156.0f;
        BOOL hasCaption = [m.type isEqualToString:@"ProfilePhotoReply"] || [m.type isEqualToString:@"AlbumContentReply"] || [m.type isEqualToString:@"ExpiringImage"] || [m.type isEqualToString:@"Album"] || [m.type isEqualToString:@"Giphy"];
        if (hasCaption) {
            NSString *cap = [TNUtils displayText:[m displaySummary]];
            CGSize csz = [OGTheme measureText:cap font:[UIFont systemFontOfSize:13.0f] width:152.0f];
            h += MAX(18.0f, csz.height) + 4.0f;
        }
    } else {
        NSString *txt = [TNUtils displayText:[m displaySummary]];
        CGSize sz = [OGTheme measureText:txt font:[UIFont systemFontOfSize:14.0f] width:innerW];
        h += MAX(20.0f, sz.height);
    }
    h += 18.0f; // timestamp row
    if (m.reactions.count > 0) h += 16.0f;
    return h + 10.0f;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section
{
    return self.messages.count;
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath
{
    OGMessage *m = [self.messages objectAtIndex:indexPath.row];
    return [self bubbleHeightForMessage:m maxWidth:tableView.bounds.size.width];
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath
{
    static NSString *cid = @"ChatMsg";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:cid];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:cid];
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        cell.backgroundColor = [OGTheme obsidianBg];
        cell.contentView.backgroundColor = [OGTheme obsidianBg];
    }
    for (UIView *sub in cell.contentView.subviews) [sub removeFromSuperview];

    OGMessage *m = [self.messages objectAtIndex:indexPath.row];
    BOOL mine = [self isMessageOutgoing:m];
    CGFloat cellW = tableView.bounds.size.width;
    CGFloat maxBubbleW = MIN(246.0f, cellW * 0.74f);
    CGFloat innerW = maxBubbleW - 20.0f;
    NSString *imgURL = [m imageMediaURL];
    NSString *txt = m.unsent ? L(@"Message unsent") : [TNUtils displayText:[m displaySummary]];

    CGFloat contentW = 0.0f, contentH = 0.0f;
    if (imgURL.length > 0 && !m.unsent) {
        contentW = 152.0f;
        contentH = 152.0f;
    } else {
        CGSize tsz = [OGTheme measureText:txt font:[UIFont systemFontOfSize:14.0f] width:innerW];
        contentW = MAX(68.0f, ceilf(tsz.width));
        contentH = MAX(20.0f, ceilf(tsz.height));
    }
    CGFloat bubbleW = MIN(maxBubbleW, MAX(contentW + 20.0f, 88.0f));
    CGFloat y = 8.0f;

    UIView *bubble = [[UIView alloc] initWithFrame:CGRectMake(mine ? (cellW - bubbleW - 10.0f) : 10.0f, 4.0f, bubbleW, 40.0f)];
    bubble.layer.cornerRadius = 11.0f;
    bubble.layer.borderWidth = 1.0f;
    if (m.unsent) {
        bubble.backgroundColor = [OGTheme cardBg];
        bubble.layer.borderColor = [OGTheme hairline].CGColor;
    } else if (mine) {
        bubble.backgroundColor = [OGTheme outgoingBubbleBg];
        bubble.layer.borderColor = [OGTheme gold].CGColor;
    } else {
        bubble.backgroundColor = [OGTheme incomingBubbleBg];
        bubble.layer.borderColor = [OGTheme hairline].CGColor;
    }

    if (m.replyPreview && !m.unsent) {
        NSString *rText = OGStr([m.replyPreview objectForKey:@"text"]) ?: L(@"Reply");
        UILabel *rl = [[UILabel alloc] initWithFrame:CGRectMake(10, y, bubbleW - 20, 16)];
        rl.backgroundColor = [UIColor clearColor];
        rl.font = [UIFont italicSystemFontOfSize:11.0f];
        rl.textColor = mine ? [UIColor colorWithWhite:0.1f alpha:0.8f] : [OGTheme goldLight];
        rl.text = [NSString stringWithFormat:@"↪ %@", rText];
        [bubble addSubview:rl];
        y += 20.0f;
    }

    if (imgURL.length > 0 && !m.unsent) {
        UIImageView *iv = [[UIImageView alloc] initWithFrame:CGRectMake(10, y, 152, 152)];
        iv.contentMode = UIViewContentModeScaleAspectFill;
        iv.clipsToBounds = YES;
        iv.layer.cornerRadius = 7.0f;
        [[OGMediaCache shared] setImageForImageView:iv url:imgURL placeholder:[OGTheme tilePlaceholderImage]];
        [bubble addSubview:iv];
        y += 156.0f;

        BOOL hasCaption = [m.type isEqualToString:@"ProfilePhotoReply"] || [m.type isEqualToString:@"AlbumContentReply"] || [m.type isEqualToString:@"ExpiringImage"] || [m.type isEqualToString:@"Album"] || [m.type isEqualToString:@"Giphy"];
        if (hasCaption) {
            CGSize csz = [OGTheme measureText:txt font:[UIFont systemFontOfSize:13.0f] width:bubbleW - 20];
            UILabel *capLbl = [[UILabel alloc] initWithFrame:CGRectMake(10, y, bubbleW - 20, MAX(18.0f, ceilf(csz.height)))];
            capLbl.backgroundColor = [UIColor clearColor];
            capLbl.numberOfLines = 0;
            capLbl.font = [UIFont systemFontOfSize:13.0f];
            capLbl.textColor = mine ? [UIColor colorWithWhite:0.06f alpha:1.0f] : [OGTheme textPrimary];
            capLbl.text = txt;
            [bubble addSubview:capLbl];
            y += capLbl.frame.size.height + 4.0f;
        }
    } else {
        UILabel *lbl = [[UILabel alloc] initWithFrame:CGRectMake(10, y, bubbleW - 20, contentH)];
        lbl.backgroundColor = [UIColor clearColor];
        lbl.numberOfLines = 0;
        lbl.font = m.unsent ? [UIFont italicSystemFontOfSize:13.0f] : [UIFont systemFontOfSize:14.0f];
        lbl.textColor = m.unsent ? [OGTheme textSecondary] : (mine ? [UIColor colorWithWhite:0.06f alpha:1.0f] : [OGTheme textPrimary]);
        lbl.text = txt;
        [bubble addSubview:lbl];
        y += contentH + 4.0f;
    }

    UILabel *timeLbl = [[UILabel alloc] initWithFrame:CGRectMake(10, y, bubbleW - 20, 14)];
    timeLbl.backgroundColor = [UIColor clearColor];
    timeLbl.font = [UIFont systemFontOfSize:10.0f];
    [OGTheme setAlignment:(mine ? UITextAlignmentRight : UITextAlignmentLeft) onLabel:timeLbl];
    timeLbl.textColor = mine ? [UIColor colorWithWhite:0.12f alpha:0.75f] : [OGTheme textSecondary];
    timeLbl.text = [OGTheme formatChatTimeMs:m.timestampMs];
    [bubble addSubview:timeLbl];
    y += 16.0f;

    if (m.reactions.count > 0 && !m.unsent) {
        NSMutableArray *tags = [NSMutableArray array];
        for (NSDictionary *r in m.reactions) {
            id raw = [OGDict(r) objectForKey:@"reactionType"];
            [tags addObject:[OGMessage displayReactionSymbol:raw]];
        }
        UILabel *rl = [[UILabel alloc] initWithFrame:CGRectMake(10, y, bubbleW - 20, 16)];
        rl.backgroundColor = [UIColor clearColor];
        rl.font = [UIFont systemFontOfSize:12.0f];
        rl.textColor = [OGTheme goldLight];
        rl.text = [tags componentsJoinedByString:@" "];
        [bubble addSubview:rl];
        y += 18.0f;
    }

    CGRect bf = bubble.frame;
    bf.size.height = y + 6.0f;
    bubble.frame = bf;
    [cell.contentView addSubview:bubble];

    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath
{
    OGMessage *m = [self.messages objectAtIndex:indexPath.row];
    double lat = 0, lon = 0;
    if ([m hasCoordinatesLat:&lat lon:&lon]) {
        NSURL *u = [NSURL URLWithString:[NSString stringWithFormat:@"http://maps.apple.com/?ll=%f,%f", lat, lon]];
        [[UIApplication sharedApplication] openURL:u];
        return;
    }
    NSString *imgURL = [m imageMediaURL];
    if (imgURL.length > 0 && !m.unsent) {
        [self showFullscreenImageURL:imgURL];
    }
}

#pragma mark - Fullscreen Photo Overlay

- (void)showFullscreenImageURL:(NSString *)url
{
    if (!self.photoOverlay) {
        self.photoOverlay = [[UIView alloc] initWithFrame:self.view.bounds];
        self.photoOverlay.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        self.photoOverlay.backgroundColor = [UIColor colorWithWhite:0.0f alpha:0.94f];
        self.photoOverlayImage = [[UIImageView alloc] initWithFrame:self.photoOverlay.bounds];
        self.photoOverlayImage.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        self.photoOverlayImage.contentMode = UIViewContentModeScaleAspectFit;
        [self.photoOverlay addSubview:self.photoOverlayImage];
        UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(hidePhotoOverlay)];
        [self.photoOverlay addGestureRecognizer:tap];
    }
    self.photoOverlay.frame = self.view.bounds;
    [self.view addSubview:self.photoOverlay];
    [[OGMediaCache shared] setImageForImageView:self.photoOverlayImage url:url placeholder:[OGTheme tilePlaceholderImage]];
}

- (void)hidePhotoOverlay
{
    [self.photoOverlay removeFromSuperview];
}

#pragma mark - Long Press Actions

- (void)onLongPressCell:(UILongPressGestureRecognizer *)gr
{
    if (gr.state != UIGestureRecognizerStateBegan) return;
    CGPoint pt = [gr locationInView:self.tableView];
    NSIndexPath *ip = [self.tableView indexPathForRowAtPoint:pt];
    if (!ip || ip.row >= (NSInteger)self.messages.count) return;

    self.actionMessage = [self.messages objectAtIndex:ip.row];
    self.activeSheetKind = 1;
    BOOL mine = [self isMessageOutgoing:self.actionMessage];

    UIActionSheet *sheet = [[UIActionSheet alloc] initWithTitle:L(@"Message Actions")
                                                       delegate:self
                                              cancelButtonTitle:nil
                                         destructiveButtonTitle:nil
                                              otherButtonTitles:nil];
    [sheet addButtonWithTitle:L(@"Reply")];
    [sheet addButtonWithTitle:L(@"Add Reaction")];
    [sheet addButtonWithTitle:L(@"Copy Text")];
    if (mine && !self.actionMessage.unsent) {
        [sheet addButtonWithTitle:L(@"Unsend Message")];
    }
    NSInteger delIdx = [sheet addButtonWithTitle:L(@"Delete for Me")];
    sheet.destructiveButtonIndex = delIdx;
    sheet.cancelButtonIndex = [sheet addButtonWithTitle:L(@"Cancel")];
    sheet.actionSheetStyle = UIActionSheetStyleBlackTranslucent;
    [sheet showInView:self.view];
}

- (void)openDrawerPicker
{
    OGChatDrawerPickerVC *vc = [[OGChatDrawerPickerVC alloc] initWithStyle:UITableViewStylePlain];
    vc.onPick = ^(OGDrawerMedia *dm) {
        [[OGClient shared] sendMessageType:@"Image"
                           targetProfileId:self.peerProfileId
                                      body:@{@"mediaId": @(dm.mediaId), @"url": dm.url ?: @""}
                          replyToMessageId:nil
                              replyPreview:nil
                                completion:^(OGMessage *message, NSError *error) {
                                    if (message) {
                                        [self.messages addObject:message];
                                        [self.tableView reloadData];
                                        [self scrollToBottomAnimated:YES];
                                    } else if (error) {
                                        [TNUtils alertWithTitle:L(@"Send Photo") message:error.localizedDescription];
                                    }
                                }];
    };
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:vc];
    [OGTheme styleNavigationController:nav];
    [self presentViewController:nav animated:YES completion:nil];
}

- (void)openGiphyPicker
{
    OGChatGiphyPickerVC *vc = [[OGChatGiphyPickerVC alloc] init];
    vc.onPick = ^(OGGiphyItem *g) {
        [[OGClient shared] sendMessageType:@"Giphy"
                           targetProfileId:self.peerProfileId
                                      body:[g messageBodyDict]
                          replyToMessageId:nil
                              replyPreview:nil
                                completion:^(OGMessage *message, NSError *error) {
                                    if (message) {
                                        [self.messages addObject:message];
                                        [self.tableView reloadData];
                                        [self scrollToBottomAnimated:YES];
                                    } else if (error) {
                                        [TNUtils alertWithTitle:L(@"Send GIF") message:error.localizedDescription];
                                    }
                                }];
    };
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:vc];
    [OGTheme styleNavigationController:nav];
    [self presentViewController:nav animated:YES completion:nil];
}

- (void)promptShareMyAlbum
{
    [[OGClient shared] fetchMyAlbumsWithCompletion:^(NSArray *albums, NSError *error) {
        if (error || !albums.count) {
            [TNUtils alertWithTitle:L(@"Albums") message:(error.localizedDescription ?: L(@"Create an album first in the Albums screen."))];
            return;
        }
        self.myAlbums = albums;
        self.activeSheetKind = 4;
        UIActionSheet *sheet = [[UIActionSheet alloc] initWithTitle:L(@"Share Album in Chat")
                                                           delegate:self
                                                  cancelButtonTitle:nil
                                             destructiveButtonTitle:nil
                                                  otherButtonTitles:nil];
        for (OGAlbum *a in albums) {
            [sheet addButtonWithTitle:a.albumName ?: L(@"Album")];
        }
        sheet.cancelButtonIndex = [sheet addButtonWithTitle:L(@"Cancel")];
        sheet.actionSheetStyle = UIActionSheetStyleBlackTranslucent;
        [sheet showInView:self.view];
    }];
}

- (void)actionSheet:(UIActionSheet *)actionSheet clickedButtonAtIndex:(NSInteger)buttonIndex
{
    if (buttonIndex == actionSheet.cancelButtonIndex) return;

    if (self.activeSheetKind == 2) {
        if (buttonIndex == 0) {
            self.pendingExpiringPhoto = NO;
            [self openPhotoPicker];
        } else if (buttonIndex == 1) {
            self.pendingExpiringPhoto = YES;
            [self openPhotoPicker];
        } else if (buttonIndex == 2) {
            [self openDrawerPicker];
        } else if (buttonIndex == 3) {
            [self promptShareMyAlbum];
        } else if (buttonIndex == 4) {
            [self openGiphyPicker];
        } else if (buttonIndex == 5) {
            double lat = [TNSettings lastLatitude];
            double lon = [TNSettings lastLongitude];
            [[OGClient shared] sendMessageType:@"Location"
                               targetProfileId:self.peerProfileId
                                          body:@{@"lat": @(lat), @"lon": @(lon)}
                              replyToMessageId:nil
                                  replyPreview:nil
                                    completion:^(OGMessage *message, NSError *error) {
                                        if (message) {
                                            [self.messages addObject:message];
                                            [self.tableView reloadData];
                                            [self scrollToBottomAnimated:YES];
                                        }
                                    }];
        }
        return;
    }

    if (self.activeSheetKind == 4 && buttonIndex >= 0 && buttonIndex < (NSInteger)self.myAlbums.count) {
        OGAlbum *alb = [self.myAlbums objectAtIndex:buttonIndex];
        [[OGClient shared] shareAlbumId:alb.albumId withProfileId:self.peerProfileId completion:^(NSError *error) {
            if (error) {
                [TNUtils alertWithTitle:L(@"Share Album") message:error.localizedDescription];
                return;
            }
            OGMessage *localCard = [[OGMessage alloc] init];
            localCard.messageId = [NSString stringWithFormat:@"alb-%lld", (long long)[[NSDate date] timeIntervalSince1970]];
            localCard.senderId = [[OGAuth shared].profileId longLongValue];
            localCard.timestampMs = (long long)([[NSDate date] timeIntervalSince1970] * 1000.0);
            localCard.type = @"Album";
            localCard.body = @{@"albumId": @(alb.albumId), @"coverUrl": alb.coverUrl ?: @""};
            [self.messages addObject:localCard];
            [self.tableView reloadData];
            [self scrollToBottomAnimated:YES];
        }];
        return;
    }

    OGMessage *m = self.actionMessage;
    if (!m) return;

    if (self.activeSheetKind == 3) {
        NSInteger reactionCode = buttonIndex + 1; // 1 = Heart, 2 = Fire, 3 = Laugh
        if (reactionCode >= 1 && reactionCode <= 3) {
            [[OGClient shared] reactToMessageId:m.messageId inConversation:self.conversationId reactionType:reactionCode completion:^(NSError *error) {
                if (!error) [self loadInitialMessages];
            }];
        }
        return;
    }

    // activeSheetKind == 1
    NSString *title = [actionSheet buttonTitleAtIndex:buttonIndex];
    if ([title isEqualToString:L(@"Reply")]) {
        self.replyingTo = m;
        self.replyBarLabel.text = [NSString stringWithFormat:@"%@ %@", L(@"Replying to:"), [m displaySummary]];
        self.replyBar.hidden = NO;
        [self layoutBars];
        [self.inputField becomeFirstResponder];
    } else if ([title isEqualToString:L(@"Add Reaction")]) {
        self.activeSheetKind = 3;
        UIActionSheet *rs = [[UIActionSheet alloc] initWithTitle:L(@"Reaction")
                                                        delegate:self
                                               cancelButtonTitle:L(@"Cancel")
                                          destructiveButtonTitle:nil
                                               otherButtonTitles:@"♥ Heart", @"* Hot / Fire", @":D Laugh", nil];
        rs.actionSheetStyle = UIActionSheetStyleBlackTranslucent;
        [rs showInView:self.view];
    } else if ([title isEqualToString:L(@"Copy Text")]) {
        [UIPasteboard generalPasteboard].string = [m displaySummary] ?: @"";
    } else if ([title isEqualToString:L(@"Unsend Message")]) {
        [[OGClient shared] unsendMessageId:m.messageId inConversation:self.conversationId completion:^(NSError *error) {
            if (!error) {
                m.unsent = YES;
                [self.tableView reloadData];
            } else {
                [TNUtils alertWithTitle:L(@"Unsend") message:error.localizedDescription];
            }
        }];
    } else if ([title isEqualToString:L(@"Delete for Me")]) {
        [[OGClient shared] deleteMessageId:m.messageId inConversation:self.conversationId completion:^(NSError *error) {
            if (!error) {
                [self.messages removeObject:m];
                [self.tableView reloadData];
            }
        }];
    }
}

@end
