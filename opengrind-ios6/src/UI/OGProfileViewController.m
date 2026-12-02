#import "OGProfileViewController.h"
#import "OGChatViewController.h"
#import "OGTheme.h"
#import "OGCommon.h"
#import "OGClient.h"
#import "OGMediaCache.h"
#import "TNUtils.h"
#import <QuartzCore/QuartzCore.h>

@interface OGProfileViewController () <UIScrollViewDelegate, UIActionSheetDelegate, UIAlertViewDelegate>
@property (nonatomic, strong) UIScrollView *mainScroll;
@property (nonatomic, strong) UIScrollView *photoScroll;
@property (nonatomic, strong) UIPageControl *pageControl;
@property (nonatomic, strong) UIButton *replyPhotoBtn;
@property (nonatomic, strong) UILabel *nameAgeLabel;
@property (nonatomic, strong) UILabel *subStatusLabel;
@property (nonatomic, strong) UIView *onlineDot;
@property (nonatomic, strong) UIButton *favBtn;
@property (nonatomic, strong) UIButton *tapBtn;
@property (nonatomic, strong) UIView *detailsContainer;
@property (nonatomic, strong) NSArray *myAlbums;
@property (nonatomic, strong) OGRightNowPost *activeRNPost;
@property (nonatomic, copy) NSString *favNoteText;
@property (nonatomic, copy) NSString *favPhoneText;
@property (nonatomic) NSInteger activeSheetKind; // 1 = tap, 2 = more, 3 = album, 4 = report reason
@property (nonatomic) NSInteger activeAlertKind; // 1 = reply photo, 2 = edit note
@property (nonatomic) BOOL recordedView;
@end

@implementation OGProfileViewController

- (void)viewDidLoad
{
    [super viewDidLoad];
    self.view.backgroundColor = [OGTheme obsidianBg];
    if ([self respondsToSelector:@selector(setEdgesForExtendedLayout:)]) {
        [self setValue:@(0) forKey:@"edgesForExtendedLayout"];
    }

    if (!self.profile && self.profileId > 0) {
        self.profile = [[OGProfile alloc] init];
        self.profile.profileId = self.profileId;
    } else if (self.profile && !self.profileId) {
        self.profileId = self.profile.profileId;
    }

    self.title = self.profile.displayName.length ? self.profile.displayName : L(@"Profile");

    UIBarButtonItem *moreBtn = [[UIBarButtonItem alloc] initWithTitle:L(@"More")
                                                                style:UIBarButtonItemStylePlain
                                                               target:self
                                                               action:@selector(onMoreActions)];
    if (self.profileList.count > 1) {
        UIBarButtonItem *nextBtn = [[UIBarButtonItem alloc] initWithTitle:@"▶"
                                                                    style:UIBarButtonItemStylePlain
                                                                   target:self
                                                                   action:@selector(onNextProfile)];
        UIBarButtonItem *prevBtn = [[UIBarButtonItem alloc] initWithTitle:@"◀"
                                                                    style:UIBarButtonItemStylePlain
                                                                   target:self
                                                                   action:@selector(onPrevProfile)];
        self.navigationItem.rightBarButtonItems = @[moreBtn, nextBtn, prevBtn];
    } else {
        self.navigationItem.rightBarButtonItem = moreBtn;
    }

    self.mainScroll = [[UIScrollView alloc] initWithFrame:self.view.bounds];
    self.mainScroll.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [self.view addSubview:self.mainScroll];

    [self buildStaticChrome];
    [self populateUI];
    [self loadFullProfile];
}

- (void)buildStaticChrome
{
    CGFloat w = self.view.bounds.size.width;
    CGFloat photoH = OGIsPad() ? 360.0f : MIN(340.0f, w);

    self.photoScroll = [[UIScrollView alloc] initWithFrame:CGRectMake(0, 0, w, photoH)];
    self.photoScroll.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    self.photoScroll.pagingEnabled = YES;
    self.photoScroll.showsHorizontalScrollIndicator = NO;
    self.photoScroll.backgroundColor = [OGTheme cardBg];
    self.photoScroll.delegate = self;
    [self.mainScroll addSubview:self.photoScroll];

    self.pageControl = [[UIPageControl alloc] initWithFrame:CGRectMake(0, photoH - 26, w, 20)];
    self.pageControl.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    self.pageControl.hidesForSinglePage = YES;
    [self.mainScroll addSubview:self.pageControl];

    self.replyPhotoBtn = [UIButton buttonWithType:UIButtonTypeCustom];
    self.replyPhotoBtn.frame = CGRectMake(w - 114, photoH - 34, 104, 26);
    self.replyPhotoBtn.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
    [OGTheme styleDarkButton:self.replyPhotoBtn];
    [self.replyPhotoBtn setTitle:L(@"Reply Photo") forState:UIControlStateNormal];
    self.replyPhotoBtn.titleLabel.font = [UIFont boldSystemFontOfSize:11.0f];
    self.replyPhotoBtn.alpha = 0.88f;
    [self.replyPhotoBtn addTarget:self action:@selector(onReplyToPhoto) forControlEvents:UIControlEventTouchUpInside];
    [self.mainScroll addSubview:self.replyPhotoBtn];

    // Summary header bar
    UIView *header = [[UIView alloc] initWithFrame:CGRectMake(0, photoH, w, 64)];
    header.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    header.backgroundColor = [OGTheme elevatedBg];
    [self.mainScroll addSubview:header];

    self.onlineDot = [[UIView alloc] initWithFrame:CGRectMake(14, 16, 12, 12)];
    self.onlineDot.layer.cornerRadius = 6.0f;
    self.onlineDot.layer.borderColor = [UIColor blackColor].CGColor;
    self.onlineDot.layer.borderWidth = 1.0f;
    [header addSubview:self.onlineDot];

    self.nameAgeLabel = [[UILabel alloc] initWithFrame:CGRectMake(32, 10, w - 46, 24)];
    self.nameAgeLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    self.nameAgeLabel.backgroundColor = [UIColor clearColor];
    self.nameAgeLabel.font = [UIFont boldSystemFontOfSize:20.0f];
    self.nameAgeLabel.textColor = [OGTheme textPrimary];
    [header addSubview:self.nameAgeLabel];

    self.subStatusLabel = [[UILabel alloc] initWithFrame:CGRectMake(14, 36, w - 28, 20)];
    self.subStatusLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    self.subStatusLabel.backgroundColor = [UIColor clearColor];
    self.subStatusLabel.font = [UIFont systemFontOfSize:13.0f];
    self.subStatusLabel.textColor = [OGTheme goldLight];
    [header addSubview:self.subStatusLabel];

    // Sticky Action Strip
    UIView *actions = [[UIView alloc] initWithFrame:CGRectMake(0, photoH + 64, w, 56)];
    actions.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    actions.backgroundColor = [OGTheme obsidianBg];
    [self.mainScroll addSubview:actions];

    CGFloat btnGap = 8.0f;
    CGFloat bw = (w - 24.0f - btnGap * 2.0f) / 3.0f;

    UIButton *chatBtn = [UIButton buttonWithType:UIButtonTypeCustom];
    chatBtn.frame = CGRectMake(12, 8, bw, 40);
    chatBtn.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleRightMargin;
    [OGTheme styleGoldButton:chatBtn];
    [chatBtn setTitle:L(@"Chat") forState:UIControlStateNormal];
    [chatBtn addTarget:self action:@selector(onChat) forControlEvents:UIControlEventTouchUpInside];
    [actions addSubview:chatBtn];

    self.tapBtn = [UIButton buttonWithType:UIButtonTypeCustom];
    self.tapBtn.frame = CGRectMake(12 + bw + btnGap, 8, bw, 40);
    self.tapBtn.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin;
    [OGTheme styleDarkButton:self.tapBtn];
    [self.tapBtn setTitle:L(@"Tap") forState:UIControlStateNormal];
    [self.tapBtn addTarget:self action:@selector(onTap) forControlEvents:UIControlEventTouchUpInside];
    [actions addSubview:self.tapBtn];

    self.favBtn = [UIButton buttonWithType:UIButtonTypeCustom];
    self.favBtn.frame = CGRectMake(12 + (bw + btnGap) * 2.0f, 8, bw, 40);
    self.favBtn.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleLeftMargin;
    [OGTheme styleDarkButton:self.favBtn];
    [self.favBtn addTarget:self action:@selector(onToggleFavorite) forControlEvents:UIControlEventTouchUpInside];
    [actions addSubview:self.favBtn];

    self.detailsContainer = [[UIView alloc] initWithFrame:CGRectMake(0, photoH + 120, w, 200)];
    self.detailsContainer.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    [self.mainScroll addSubview:self.detailsContainer];
}

- (void)loadFullProfile
{
    if (self.profileId <= 0) return;
    self.activeRNPost = nil;
    self.favNoteText = @"";
    self.favPhoneText = @"";

    long long targetId = self.profileId;
    [[OGClient shared] fetchProfileWithId:targetId completion:^(OGProfile *full, NSError *error) {
        if (targetId != self.profileId) return;
        if (full && full.profileId > 0) {
            self.profile = full;
            [self populateUI];
        }
        if (!self.recordedView) {
            self.recordedView = YES;
            [[OGClient shared] recordViewForProfileId:targetId completion:nil];
        }
    }];

    [[OGClient shared] fetchProfileRightNowPost:targetId completion:^(OGRightNowPost *post, NSError *error) {
        if (targetId != self.profileId) return;
        self.activeRNPost = post;
        [self populateUI];
    }];

    [[OGClient shared] fetchFavoriteNoteForProfileId:targetId completion:^(NSString *notes, NSString *phoneNumber, NSError *error) {
        if (targetId != self.profileId) return;
        self.favNoteText = notes ?: @"";
        self.favPhoneText = phoneNumber ?: @"";
        [self populateUI];
    }];
}

- (void)onPrevProfile
{
    if (self.profileList.count <= 1) return;
    self.currentIndex = (self.currentIndex - 1 + (NSInteger)self.profileList.count) % (NSInteger)self.profileList.count;
    [self switchToIndexedProfile];
}

- (void)onNextProfile
{
    if (self.profileList.count <= 1) return;
    self.currentIndex = (self.currentIndex + 1) % (NSInteger)self.profileList.count;
    [self switchToIndexedProfile];
}

- (void)switchToIndexedProfile
{
    OGProfile *p = [self.profileList objectAtIndex:(NSUInteger)self.currentIndex];
    self.profile = p;
    self.profileId = p.profileId;
    self.recordedView = NO;
    [self populateUI];
    [self loadFullProfile];
    [self.mainScroll setContentOffset:CGPointZero animated:YES];
}

- (NSArray *)photoURLList
{
    return [self.profile allFullImageURLs];
}

- (void)populateUI
{
    OGProfile *p = self.profile;
    self.title = p.displayName.length ? p.displayName : [NSString stringWithFormat:@"#%lld", p.profileId];

    // Photo gallery
    for (UIView *v in self.photoScroll.subviews) [v removeFromSuperview];
    NSArray *urls = [self photoURLList];
    CGFloat w = self.photoScroll.bounds.size.width;
    CGFloat h = self.photoScroll.bounds.size.height;
    NSUInteger count = MAX(1, urls.count);
    self.photoScroll.contentSize = CGSizeMake(w * count, h);
    self.pageControl.numberOfPages = (NSInteger)urls.count;
    self.pageControl.currentPage = 0;

    if (urls.count == 0) {
        UIImageView *iv = [[UIImageView alloc] initWithFrame:CGRectMake(0, 0, w, h)];
        iv.contentMode = UIViewContentModeScaleAspectFit;
        iv.image = [OGTheme tilePlaceholderImage];
        [self.photoScroll addSubview:iv];
        self.replyPhotoBtn.hidden = YES;
    } else {
        for (NSUInteger i = 0; i < urls.count; i++) {
            UIImageView *iv = [[UIImageView alloc] initWithFrame:CGRectMake(i * w, 0, w, h)];
            iv.contentMode = UIViewContentModeScaleAspectFill;
            iv.clipsToBounds = YES;
            [[OGMediaCache shared] setImageForImageView:iv url:[urls objectAtIndex:i] placeholder:[OGTheme tilePlaceholderImage]];
            [self.photoScroll addSubview:iv];
        }
        self.replyPhotoBtn.hidden = (p.mediaHashes.count == 0);
    }

    // Online dot + Headline
    self.onlineDot.backgroundColor = p.isOnline ? [OGTheme onlineGreen] : [OGTheme textSecondary];
    if (p.age > 0 && p.showAge) {
        self.nameAgeLabel.text = [NSString stringWithFormat:@"%@, %ld", p.displayName.length ? p.displayName : L(@"Member"), (long)p.age];
    } else {
        self.nameAgeLabel.text = p.displayName.length ? p.displayName : [NSString stringWithFormat:@"ID %lld", p.profileId];
    }

    NSMutableArray *subs = [NSMutableArray array];
    if (p.isOnline) [subs addObject:L(@"Online Now")];
    else if (p.lastOnlineMs > 0) [subs addObject:[NSString stringWithFormat:@"%@ %@", L(@"Seen"), [OGTheme formatRelativeMs:p.lastOnlineMs]]];
    if (p.hasDistance) [subs addObject:[OGTheme formatDistance:p.distanceMeters]];
    if (p.isVisiting) [subs addObject:L(@"Exploring")];
    self.subStatusLabel.text = [subs componentsJoinedByString:@" • "];

    [self.favBtn setTitle:(p.isFavorite ? @"★ Saved" : @"☆ Save") forState:UIControlStateNormal];
    [self.tapBtn setTitle:(p.tapped ? @"Tapped ✓" : L(@"Tap")) forState:UIControlStateNormal];

    // Details cards
    for (UIView *v in self.detailsContainer.subviews) [v removeFromSuperview];
    CGFloat dw = self.detailsContainer.bounds.size.width;
    CGFloat y = 6.0f;

    if (p.aboutMe.length > 0) {
        y = [self addCardWithTitle:L(@"ABOUT ME") rows:@[p.aboutMe] atY:y width:dw];
    }

    if (p.rightNowText.length > 0 || self.activeRNPost) {
        NSString *rnBody = self.activeRNPost.text.length ? self.activeRNPost.text : (p.rightNowText ?: L(@"Active Right Now post"));
        NSString *rnTag = self.activeRNPost.hosting ? [NSString stringWithFormat:@"%@\n[HOSTING]", rnBody] : rnBody;
        y = [self addCardWithTitle:L(@"RIGHT NOW") rows:@[rnTag] atY:y width:dw];
    }

    if (p.isFavorite || self.favNoteText.length > 0 || self.favPhoneText.length > 0) {
        NSMutableArray *noteRows = [NSMutableArray array];
        if (self.favNoteText.length) [noteRows addObject:self.favNoteText];
        if (self.favPhoneText.length) [noteRows addObject:[NSString stringWithFormat:@"Phone: %@", self.favPhoneText]];
        if (!noteRows.count) [noteRows addObject:L(@"No private note saved yet.")];
        y = [self addCardWithTitle:L(@"PRIVATE NOTE") rows:noteRows atY:y width:dw];
    }

    NSMutableArray *stats = [NSMutableArray array];
    NSString *pos = [OGProfile positionName:p.sexualPosition];
    if (pos.length) [stats addObject:[NSString stringWithFormat:@"%@: %@", L(@"Position"), pos]];
    NSString *bt = [OGProfile bodyTypeName:p.bodyType];
    if (bt.length) [stats addObject:[NSString stringWithFormat:@"%@: %@", L(@"Body Type"), bt]];
    NSString *rel = [OGProfile relationshipName:p.relationshipStatus];
    if (rel.length) [stats addObject:[NSString stringWithFormat:@"%@: %@", L(@"Relationship"), rel]];
    NSString *eth = [OGProfile ethnicityName:p.ethnicity];
    if (eth.length) [stats addObject:[NSString stringWithFormat:@"%@: %@", L(@"Ethnicity"), eth]];
    NSString *hiv = [OGProfile hivStatusName:p.hivStatus];
    if (hiv.length) [stats addObject:[NSString stringWithFormat:@"%@: %@", L(@"Status"), hiv]];
    if (p.heightCm > 0) [stats addObject:[NSString stringWithFormat:@"%@: %.0f cm", L(@"Height"), p.heightCm]];
    if (p.weightGrams > 0) [stats addObject:[NSString stringWithFormat:@"%@: %.1f kg", L(@"Weight"), p.weightGrams / 1000.0]];

    if (p.lookingFor.count > 0) {
        NSMutableArray *names = [NSMutableArray array];
        for (NSNumber *n in p.lookingFor) {
            NSString *s = [OGProfile lookingForName:[n integerValue]];
            if (s.length) [names addObject:s];
        }
        if (names.count) [stats addObject:[NSString stringWithFormat:@"%@: %@", L(@"Looking For"), [names componentsJoinedByString:@", "]]];
    }
    if (p.tribes.count > 0) {
        NSMutableArray *names = [NSMutableArray array];
        for (NSNumber *n in p.tribes) {
            NSString *s = [OGProfile tribeName:[n integerValue]];
            if (s.length) [names addObject:s];
        }
        if (names.count) [stats addObject:[NSString stringWithFormat:@"%@: %@", L(@"Tribes"), [names componentsJoinedByString:@", "]]];
    }
    if (p.meetAt.count > 0) {
        NSMutableArray *names = [NSMutableArray array];
        for (NSNumber *n in p.meetAt) {
            NSString *s = [OGProfile meetAtName:[n integerValue]];
            if (s.length) [names addObject:s];
        }
        if (names.count) [stats addObject:[NSString stringWithFormat:@"%@: %@", L(@"Meet At"), [names componentsJoinedByString:@", "]]];
    }
    if (p.instagramId.length) [stats addObject:[NSString stringWithFormat:@"Instagram: @%@", p.instagramId]];
    if (p.twitterId.length) [stats addObject:[NSString stringWithFormat:@"X/Twitter: @%@", p.twitterId]];
    [stats addObject:[NSString stringWithFormat:@"Profile ID: %lld", p.profileId]];

    y = [self addCardWithTitle:L(@"DETAILS") rows:stats atY:y width:dw];

    CGRect df = self.detailsContainer.frame;
    df.size.height = y + 20.0f;
    self.detailsContainer.frame = df;
    self.mainScroll.contentSize = CGSizeMake(dw, CGRectGetMaxY(self.detailsContainer.frame));
}

- (CGFloat)addCardWithTitle:(NSString *)title rows:(NSArray *)rows atY:(CGFloat)y width:(CGFloat)w
{
    CGFloat cardW = w - 24.0f;
    UIView *card = [[UIView alloc] initWithFrame:CGRectMake(12, y, cardW, 40)];
    card.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    card.backgroundColor = [OGTheme cardBg];
    card.layer.cornerRadius = 10.0f;
    card.layer.borderColor = [OGTheme hairline].CGColor;
    card.layer.borderWidth = 1.0f;

    UILabel *hdr = [[UILabel alloc] initWithFrame:CGRectMake(12, 10, cardW - 24, 16)];
    hdr.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    hdr.backgroundColor = [UIColor clearColor];
    hdr.font = [UIFont boldSystemFontOfSize:11.0f];
    hdr.textColor = [OGTheme gold];
    hdr.text = title;
    [card addSubview:hdr];

    CGFloat cy = 32.0f;
    UIFont *font = [UIFont systemFontOfSize:14.0f];
    for (NSString *line in rows) {
        CGSize constrained = [OGTheme measureText:line font:font width:cardW - 24];
        UILabel *lbl = [[UILabel alloc] initWithFrame:CGRectMake(12, cy, cardW - 24, MAX(20.0f, constrained.height))];
        lbl.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        lbl.backgroundColor = [UIColor clearColor];
        lbl.font = font;
        lbl.textColor = [OGTheme textPrimary];
        lbl.numberOfLines = 0;
        lbl.text = line;
        [card addSubview:lbl];
        cy += lbl.frame.size.height + 6.0f;
    }

    CGRect cf = card.frame;
    cf.size.height = cy + 6.0f;
    card.frame = cf;
    [self.detailsContainer addSubview:card];
    return y + cf.size.height + 12.0f;
}

- (void)scrollViewDidScroll:(UIScrollView *)scrollView
{
    if (scrollView == self.photoScroll && scrollView.bounds.size.width > 0) {
        NSInteger page = (NSInteger)round(scrollView.contentOffset.x / scrollView.bounds.size.width);
        self.pageControl.currentPage = page;
    }
}

#pragma mark - Actions

- (void)onChat
{
    OGChatViewController *chat = [[OGChatViewController alloc] init];
    chat.peerProfileId = self.profileId;
    chat.peerName = self.profile.displayName;
    chat.peerProfile = self.profile;
    chat.conversationId = [OGChatViewController directConversationIdForPeerId:self.profileId];
    [self.navigationController pushViewController:chat animated:YES];
}

- (void)onTap
{
    self.activeSheetKind = 1;
    UIActionSheet *sheet = [[UIActionSheet alloc] initWithTitle:L(@"Send Tap")
                                                       delegate:self
                                              cancelButtonTitle:L(@"Cancel")
                                         destructiveButtonTitle:nil
                                              otherButtonTitles:L(@"Friendly Wave"), L(@"Flame / Hot"), L(@"Looking Now"), nil];
    sheet.actionSheetStyle = UIActionSheetStyleBlackTranslucent;
    [sheet showInView:self.view];
}

- (void)onToggleFavorite
{
    BOOL next = !self.profile.isFavorite;
    [[OGClient shared] setFavorite:next forProfileId:self.profileId completion:^(NSError *error) {
        if (error) {
            [TNUtils alertWithTitle:L(@"Favorite") message:error.localizedDescription];
            return;
        }
        self.profile.isFavorite = next;
        [self.favBtn setTitle:(next ? @"★ Saved" : @"☆ Save") forState:UIControlStateNormal];
    }];
}

- (void)onMoreActions
{
    self.activeSheetKind = 2;
    UIActionSheet *sheet = [[UIActionSheet alloc] initWithTitle:self.profile.displayName ?: L(@"Profile Options")
                                                       delegate:self
                                              cancelButtonTitle:L(@"Cancel")
                                         destructiveButtonTitle:L(@"Block Profile")
                                              otherButtonTitles:L(@"Share My Album"), L(@"Edit Private Note"), L(@"Hide Profile"), L(@"Report Profile"), L(@"Copy Profile ID"), nil];
    sheet.actionSheetStyle = UIActionSheetStyleBlackTranslucent;
    [sheet showInView:self.view];
}

- (void)onReplyToPhoto
{
    if (!self.profile.mediaHashes.count) return;
    self.activeAlertKind = 1;
    UIAlertView *av = [[UIAlertView alloc] initWithTitle:L(@"Reply to Profile Photo")
                                                 message:nil
                                                delegate:self
                                       cancelButtonTitle:L(@"Cancel")
                                       otherButtonTitles:L(@"Send"), nil];
    av.alertViewStyle = UIAlertViewStylePlainTextInput;
    [av textFieldAtIndex:0].placeholder = L(@"Say something about this photo...");
    [av show];
}

- (void)onEditPrivateNote
{
    self.activeAlertKind = 2;
    UIAlertView *av = [[UIAlertView alloc] initWithTitle:L(@"Private Note")
                                                 message:L(@"Saved only on your account for this profile:")
                                                delegate:self
                                       cancelButtonTitle:L(@"Cancel")
                                       otherButtonTitles:L(@"Save"), nil];
    av.alertViewStyle = UIAlertViewStylePlainTextInput;
    [av textFieldAtIndex:0].text = self.favNoteText ?: @"";
    [av show];
}

- (void)alertView:(UIAlertView *)alertView clickedButtonAtIndex:(NSInteger)buttonIndex
{
    if (buttonIndex != 1) return;
    NSString *text = [[alertView textFieldAtIndex:0].text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];

    if (self.activeAlertKind == 1) {
        if (!text.length || !self.profile.mediaHashes.count) return;
        NSInteger idx = MIN(MAX(0, self.pageControl.currentPage), (NSInteger)self.profile.mediaHashes.count - 1);
        NSString *hash = [self.profile.mediaHashes objectAtIndex:(NSUInteger)idx];
        NSDictionary *body = @{@"imageHash": hash ?: @"", @"photoContentReply": text};
        [[OGClient shared] sendMessageType:@"ProfilePhotoReply"
                           targetProfileId:self.profileId
                                      body:body
                          replyToMessageId:nil
                              replyPreview:nil
                                completion:^(OGMessage *message, NSError *error) {
                                    if (error) [TNUtils alertWithTitle:L(@"Reply Failed") message:error.localizedDescription];
                                    else [self onChat];
                                }];
    } else if (self.activeAlertKind == 2) {
        [[OGClient shared] saveFavoriteNoteForProfileId:self.profileId notes:text phoneNumber:self.favPhoneText completion:^(NSError *error) {
            if (error) {
                [TNUtils alertWithTitle:L(@"Note") message:error.localizedDescription];
            } else {
                self.favNoteText = text;
                [self populateUI];
            }
        }];
    }
}

- (void)promptReportProfile
{
    self.activeSheetKind = 4;
    UIActionSheet *sheet = [[UIActionSheet alloc] initWithTitle:L(@"Report Profile")
                                                       delegate:self
                                              cancelButtonTitle:L(@"Cancel")
                                         destructiveButtonTitle:nil
                                              otherButtonTitles:L(@"Spam / Bots"), L(@"Harassment / Bullying"), L(@"Hate Speech"), L(@"Explicit / Nudity"), L(@"Impersonation"), L(@"Illegal Activity"), nil];
    sheet.actionSheetStyle = UIActionSheetStyleBlackTranslucent;
    [sheet showInView:self.view];
}

- (void)promptShareAlbum
{
    [[OGClient shared] fetchMyAlbumsWithCompletion:^(NSArray *albums, NSError *error) {
        if (error || !albums.count) {
            [TNUtils alertWithTitle:L(@"Albums") message:(error.localizedDescription ?: L(@"Create an album first in the Albums tab."))];
            return;
        }
        self.myAlbums = albums;
        self.activeSheetKind = 3;
        UIActionSheet *sheet = [[UIActionSheet alloc] initWithTitle:L(@"Share Album")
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

    if (self.activeSheetKind == 1) {
        OGTapType tt = OGTapTypeFriendly;
        if (buttonIndex == 1) tt = OGTapTypeHot;
        else if (buttonIndex == 2) tt = OGTapTypeLooking;
        [[OGClient shared] sendTapType:tt toProfileId:self.profileId completion:^(NSError *error) {
            if (error) {
                [TNUtils alertWithTitle:L(@"Tap") message:error.localizedDescription];
            } else {
                self.profile.tapped = YES;
                [self.tapBtn setTitle:@"Tapped ✓" forState:UIControlStateNormal];
            }
        }];
        return;
    }

    if (self.activeSheetKind == 2) {
        if (buttonIndex == actionSheet.destructiveButtonIndex) {
            [[OGClient shared] blockProfileId:self.profileId completion:^(NSError *error) {
                if (!error) [self.navigationController popViewControllerAnimated:YES];
                else [TNUtils alertWithTitle:L(@"Block") message:error.localizedDescription];
            }];
        } else if (buttonIndex == 1) {
            [self promptShareAlbum];
        } else if (buttonIndex == 2) {
            [self onEditPrivateNote];
        } else if (buttonIndex == 3) {
            [[OGClient shared] hideProfileId:self.profileId completion:^(NSError *error) {
                if (!error) [self.navigationController popViewControllerAnimated:YES];
                else [TNUtils alertWithTitle:L(@"Hide") message:error.localizedDescription];
            }];
        } else if (buttonIndex == 4) {
            [self promptReportProfile];
        } else if (buttonIndex == 5) {
            [UIPasteboard generalPasteboard].string = [NSString stringWithFormat:@"%lld", self.profileId];
            [TNUtils alertWithTitle:L(@"Copied") message:[NSString stringWithFormat:@"%lld", self.profileId]];
        }
        return;
    }

    if (self.activeSheetKind == 4) {
        NSArray *reasons = @[@"SPAM", @"HARASSMENT_BULLYING", @"HATE_DISCRIMINATION", @"NUDITY_PORNOGRAPHY", @"IMPERSONATION", @"ILLEGAL_ACTIVITY"];
        NSString *reason = (buttonIndex >= 0 && buttonIndex < (NSInteger)reasons.count) ? [reasons objectAtIndex:buttonIndex] : @"SPAM";
        [[OGClient shared] reportProfileId:self.profileId reason:reason comment:@"" location:@"PROFILE_INFORMATION" completion:^(NSError *error) {
            if (error) [TNUtils alertWithTitle:L(@"Report") message:error.localizedDescription];
            else [TNUtils alertWithTitle:L(@"Reported") message:L(@"Report submitted.")];
        }];
        return;
    }

    if (self.activeSheetKind == 3 && buttonIndex >= 0 && buttonIndex < (NSInteger)self.myAlbums.count) {
        OGAlbum *alb = [self.myAlbums objectAtIndex:buttonIndex];
        [[OGClient shared] shareAlbumId:alb.albumId withProfileId:self.profileId completion:^(NSError *error) {
            if (error) [TNUtils alertWithTitle:L(@"Share Album") message:error.localizedDescription];
            else [TNUtils alertWithTitle:L(@"Shared") message:alb.albumName];
        }];
    }
}

@end
