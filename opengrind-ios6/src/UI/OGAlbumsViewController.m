#import "OGAlbumsViewController.h"
#import "OGTheme.h"
#import "OGCommon.h"
#import "OGClient.h"
#import "OGMediaCache.h"
#import "OGModels.h"
#import "TNUtils.h"
#import <QuartzCore/QuartzCore.h>

@interface OGAlbumDetailViewController : UIViewController <UIAlertViewDelegate, UIActionSheetDelegate, UITableViewDataSource, UITableViewDelegate>
@property (nonatomic, strong) OGAlbum *album;
@property (nonatomic, strong) UIScrollView *scrollView;
@property (nonatomic, strong) UIView *overlay;
@property (nonatomic, strong) UIImageView *overlayImage;
@property (nonatomic, strong) OGAlbumContent *selectedItem;
@property (nonatomic) NSInteger activeSheetKind; // 1 = mine menu, 2 = item tap
@property (nonatomic) NSInteger activeAlertKind; // 1 = share, 2 = rename, 3 = unshare, 4 = reply
@end

@implementation OGAlbumDetailViewController

- (void)viewDidLoad
{
    [super viewDidLoad];
    self.title = self.album.albumName.length ? self.album.albumName : L(@"Album");
    self.view.backgroundColor = [OGTheme obsidianBg];
    if ([self respondsToSelector:@selector(setEdgesForExtendedLayout:)]) {
        [self setValue:@(0) forKey:@"edgesForExtendedLayout"];
    }

    if (self.album.isMine) {
        self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:L(@"Actions")
                                                                                  style:UIBarButtonItemStylePlain
                                                                                 target:self
                                                                                 action:@selector(onMineActions)];
    }

    self.scrollView = [[UIScrollView alloc] initWithFrame:self.view.bounds];
    self.scrollView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [self.view addSubview:self.scrollView];

    [self renderContents];
    [[OGClient shared] fetchAlbumDetail:self.album.albumId completion:^(OGAlbum *detail, NSError *error) {
        if (detail) {
            self.album = detail;
            self.title = detail.albumName.length ? detail.albumName : self.title;
            [self renderContents];
        }
    }];
}

- (void)renderContents
{
    for (UIView *v in self.scrollView.subviews) [v removeFromSuperview];
    CGFloat w = self.view.bounds.size.width;
    NSInteger cols = OGIsPad() ? 4 : 3;
    CGFloat gap = 4.0f;
    CGFloat tile = floorf((w - gap * (cols + 1)) / (float)cols);

    if (!self.album.contents.count) {
        UILabel *lbl = [[UILabel alloc] initWithFrame:CGRectMake(20, 80, w - 40, 40)];
        lbl.backgroundColor = [UIColor clearColor];
        [OGTheme setAlignment:UITextAlignmentCenter onLabel:lbl];
        lbl.textColor = [OGTheme textSecondary];
        lbl.text = L(@"No items in this album yet.");
        [self.scrollView addSubview:lbl];
        return;
    }

    for (NSUInteger i = 0; i < self.album.contents.count; i++) {
        OGAlbumContent *item = [self.album.contents objectAtIndex:i];
        NSInteger r = (NSInteger)(i / cols);
        NSInteger c = (NSInteger)(i % cols);
        UIButton *btn = [UIButton buttonWithType:UIButtonTypeCustom];
        btn.frame = CGRectMake(gap + c * (tile + gap), gap + r * (tile + gap), tile, tile);
        btn.tag = (NSInteger)i;
        btn.backgroundColor = [OGTheme cardBg];
        btn.layer.borderColor = [OGTheme hairline].CGColor;
        btn.layer.borderWidth = 1.0f;
        [btn addTarget:self action:@selector(onTapItem:) forControlEvents:UIControlEventTouchUpInside];

        UIImageView *iv = [[UIImageView alloc] initWithFrame:btn.bounds];
        iv.contentMode = UIViewContentModeScaleAspectFill;
        iv.clipsToBounds = YES;
        [[OGMediaCache shared] setImageForImageView:iv url:item.thumbUrl.length ? item.thumbUrl : item.fullUrl placeholder:[OGTheme tilePlaceholderImage]];
        [btn addSubview:iv];
        [self.scrollView addSubview:btn];
    }

    NSInteger rows = (NSInteger)((self.album.contents.count + cols - 1) / cols);
    self.scrollView.contentSize = CGSizeMake(w, rows * (tile + gap) + gap);
}

- (void)showFullscreenForItem:(OGAlbumContent *)item
{
    NSString *url = item.fullUrl.length ? item.fullUrl : item.thumbUrl;
    if (!url.length) return;

    if (!self.overlay) {
        self.overlay = [[UIView alloc] initWithFrame:self.view.bounds];
        self.overlay.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        self.overlay.backgroundColor = [UIColor colorWithWhite:0.0f alpha:0.95f];
        self.overlayImage = [[UIImageView alloc] initWithFrame:self.overlay.bounds];
        self.overlayImage.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        self.overlayImage.contentMode = UIViewContentModeScaleAspectFit;
        [self.overlay addSubview:self.overlayImage];
        UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(onCloseOverlay)];
        [self.overlay addGestureRecognizer:tap];
    }
    self.overlay.frame = self.view.bounds;
    [self.view addSubview:self.overlay];
    [[OGMediaCache shared] setImageForImageView:self.overlayImage url:url placeholder:[OGTheme tilePlaceholderImage]];
}

- (void)onTapItem:(UIButton *)btn
{
    if (btn.tag < 0 || btn.tag >= (NSInteger)self.album.contents.count) return;
    self.selectedItem = [self.album.contents objectAtIndex:btn.tag];
    self.activeSheetKind = 2;

    UIActionSheet *sheet = nil;
    if (self.album.isMine) {
        sheet = [[UIActionSheet alloc] initWithTitle:L(@"Album Item")
                                            delegate:self
                                   cancelButtonTitle:L(@"Cancel")
                              destructiveButtonTitle:L(@"Remove from Album")
                                   otherButtonTitles:L(@"View Fullscreen"), nil];
    } else {
        sheet = [[UIActionSheet alloc] initWithTitle:L(@"Shared Album Item")
                                            delegate:self
                                   cancelButtonTitle:L(@"Cancel")
                              destructiveButtonTitle:nil
                                   otherButtonTitles:L(@"View Fullscreen"), L(@"React ♥"), L(@"Reply in Chat..."), nil];
    }
    sheet.actionSheetStyle = UIActionSheetStyleBlackTranslucent;
    [sheet showInView:self.view];
}

- (void)onCloseOverlay
{
    [self.overlay removeFromSuperview];
}

- (void)onMineActions
{
    self.activeSheetKind = 1;
    UIActionSheet *sheet = [[UIActionSheet alloc] initWithTitle:self.album.albumName ?: L(@"Album")
                                                       delegate:self
                                              cancelButtonTitle:L(@"Cancel")
                                         destructiveButtonTitle:nil
                                              otherButtonTitles:L(@"Share with Profile ID"), L(@"Unshare Profile ID"), L(@"Rename Album"), L(@"Add Latest Drawer Photo"), nil];
    sheet.actionSheetStyle = UIActionSheetStyleBlackTranslucent;
    [sheet showInView:self.view];
}

- (void)actionSheet:(UIActionSheet *)actionSheet clickedButtonAtIndex:(NSInteger)buttonIndex
{
    if (buttonIndex == actionSheet.cancelButtonIndex) return;

    if (self.activeSheetKind == 1) {
        if (buttonIndex == 0) {
            [self promptInputTitle:L(@"Share Album") message:L(@"Enter recipient Profile ID:") initial:@"" kind:1 keyboard:UIKeyboardTypeNumberPad];
        } else if (buttonIndex == 1) {
            [self promptInputTitle:L(@"Unshare Album") message:L(@"Enter Profile ID to unshare:") initial:@"" kind:3 keyboard:UIKeyboardTypeNumberPad];
        } else if (buttonIndex == 2) {
            [self promptInputTitle:L(@"Rename Album") message:nil initial:self.album.albumName kind:2 keyboard:UIKeyboardTypeDefault];
        } else if (buttonIndex == 3) {
            [[OGClient shared] fetchChatDrawerMediaWithCompletion:^(NSArray *drawerItems, NSError *error) {
                OGDrawerMedia *first = [drawerItems firstObject];
                if (!first) {
                    [TNUtils alertWithTitle:L(@"Drawer Empty") message:error.localizedDescription ?: L(@"Send a chat photo first so it appears in your uploads drawer.")];
                    return;
                }
                [[OGClient shared] addDrawerMediaId:first.mediaId toAlbumId:self.album.albumId completion:^(NSError *addErr) {
                    if (addErr) [TNUtils alertWithTitle:L(@"Add Media") message:addErr.localizedDescription];
                    else [[OGClient shared] fetchAlbumDetail:self.album.albumId completion:^(OGAlbum *detail, NSError *e2) {
                        if (detail) { self.album = detail; [self renderContents]; }
                    }];
                }];
            }];
        }
        return;
    }

    OGAlbumContent *it = self.selectedItem;
    if (!it) return;

    if (self.album.isMine) {
        if (buttonIndex == actionSheet.destructiveButtonIndex) {
            [[OGClient shared] deleteAlbumId:self.album.albumId contentId:it.contentId completion:^(NSError *error) {
                if (!error) {
                    NSMutableArray *arr = [self.album.contents mutableCopy];
                    [arr removeObject:it];
                    self.album.contents = arr;
                    [self renderContents];
                } else {
                    [TNUtils alertWithTitle:L(@"Delete") message:error.localizedDescription];
                }
            }];
        } else if (buttonIndex == 1) {
            [self showFullscreenForItem:it];
        }
    } else {
        if (buttonIndex == 0) {
            [self showFullscreenForItem:it];
        } else if (buttonIndex == 1 && self.album.ownerProfileId > 0) {
            NSDictionary *body = @{@"albumId": @(self.album.albumId), @"albumContentId": @(it.contentId)};
            [[OGClient shared] sendMessageType:@"AlbumContentReaction" targetProfileId:self.album.ownerProfileId body:body replyToMessageId:nil replyPreview:nil completion:^(OGMessage *m, NSError *err) {
                if (err) [TNUtils alertWithTitle:L(@"React") message:err.localizedDescription];
                else [TNUtils alertWithTitle:L(@"Sent") message:L(@"Album reaction sent.")];
            }];
        } else if (buttonIndex == 2 && self.album.ownerProfileId > 0) {
            [self promptInputTitle:L(@"Reply to Album Photo") message:nil initial:@"" kind:4 keyboard:UIKeyboardTypeDefault];
        }
    }
}

- (void)promptInputTitle:(NSString *)title message:(NSString *)msg initial:(NSString *)val kind:(NSInteger)kind keyboard:(UIKeyboardType)kb
{
    self.activeAlertKind = kind;
    UIAlertView *av = [[UIAlertView alloc] initWithTitle:title
                                                 message:msg
                                                delegate:self
                                       cancelButtonTitle:L(@"Cancel")
                                       otherButtonTitles:L(@"Confirm"), nil];
    av.alertViewStyle = UIAlertViewStylePlainTextInput;
    [av textFieldAtIndex:0].text = val ?: @"";
    [av textFieldAtIndex:0].keyboardType = kb;
    [av show];
}

- (void)alertView:(UIAlertView *)alertView clickedButtonAtIndex:(NSInteger)buttonIndex
{
    if (buttonIndex != 1) return;
    NSString *val = [alertView textFieldAtIndex:0].text ?: @"";
    if (self.activeAlertKind == 1) {
        long long pid = [val longLongValue];
        if (pid > 0) {
            [[OGClient shared] shareAlbumId:self.album.albumId withProfileId:pid completion:^(NSError *error) {
                if (error) [TNUtils alertWithTitle:L(@"Share") message:error.localizedDescription];
                else [TNUtils alertWithTitle:L(@"Shared") message:L(@"Album shared successfully.")];
            }];
        }
    } else if (self.activeAlertKind == 2 && val.length > 0) {
        [[OGClient shared] renameAlbumId:self.album.albumId name:val completion:^(NSError *error) {
            if (error) [TNUtils alertWithTitle:L(@"Rename") message:error.localizedDescription];
            else { self.album.albumName = val; self.title = val; }
        }];
    } else if (self.activeAlertKind == 3) {
        long long pid = [val longLongValue];
        if (pid > 0) {
            [[OGClient shared] unshareAlbumId:self.album.albumId fromProfileId:pid completion:^(NSError *error) {
                if (error) [TNUtils alertWithTitle:L(@"Unshare") message:error.localizedDescription];
                else [TNUtils alertWithTitle:L(@"Updated") message:L(@"Access revoked.")];
            }];
        }
    } else if (self.activeAlertKind == 4 && val.length > 0 && self.selectedItem && self.album.ownerProfileId > 0) {
        NSDictionary *body = @{@"albumId": @(self.album.albumId), @"albumContentId": @(self.selectedItem.contentId), @"albumContentReply": val};
        [[OGClient shared] sendMessageType:@"AlbumContentReply" targetProfileId:self.album.ownerProfileId body:body replyToMessageId:nil replyPreview:nil completion:^(OGMessage *m, NSError *err) {
            if (err) [TNUtils alertWithTitle:L(@"Reply") message:err.localizedDescription];
            else [TNUtils alertWithTitle:L(@"Sent") message:L(@"Reply delivered.")];
        }];
    }
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section { return 0; }
- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath { return nil; }

@end

@interface OGAlbumsViewController () <UITableViewDataSource, UITableViewDelegate, UIAlertViewDelegate>
@property (nonatomic, strong) UISegmentedControl *segControl;
@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) UILabel *emptyLabel;
@property (nonatomic, strong) UIActivityIndicatorView *spinner;
@property (nonatomic, strong) id refreshControl;

@property (nonatomic, strong) NSMutableArray *myAlbums;
@property (nonatomic, strong) NSMutableArray *sharedAlbums;
@property (nonatomic) BOOL loading;
@end

@implementation OGAlbumsViewController

- (void)viewDidLoad
{
    [super viewDidLoad];
    self.title = L(@"Albums");
    self.view.backgroundColor = [OGTheme obsidianBg];
    if ([self respondsToSelector:@selector(setEdgesForExtendedLayout:)]) {
        [self setValue:@(0) forKey:@"edgesForExtendedLayout"];
    }

    self.myAlbums = [NSMutableArray array];
    self.sharedAlbums = [NSMutableArray array];

    self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemAdd
                                                                                          target:self
                                                                                          action:@selector(onCreateAlbum)];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemRefresh
                                                                                           target:self
                                                                                           action:@selector(onReload)];

    CGFloat w = self.view.bounds.size.width;
    UIView *segWrap = [[UIView alloc] initWithFrame:CGRectMake(0, 0, w, 44)];
    segWrap.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    segWrap.backgroundColor = [OGTheme elevatedBg];
    [self.view addSubview:segWrap];

    self.segControl = [[UISegmentedControl alloc] initWithItems:@[L(@"My Albums"), L(@"Shared With Me")]];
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

- (NSMutableArray *)currentArray
{
    return (self.segControl.selectedSegmentIndex == 0) ? self.myAlbums : self.sharedAlbums;
}

- (void)onTabChanged
{
    self.emptyLabel.hidden = ([self currentArray].count > 0);
    [self.tableView reloadData];
    [self onReload];
}

- (void)onReload
{
    if (self.loading) return;
    self.loading = YES;
    NSInteger idx = self.segControl.selectedSegmentIndex;
    if (![self currentArray].count) [self.spinner startAnimating];

    void (^done)(NSArray *, NSError *) = ^(NSArray *albums, NSError *error) {
        self.loading = NO;
        [self.spinner stopAnimating];
        if (self.refreshControl && [self.refreshControl respondsToSelector:@selector(endRefreshing)]) {
            [self.refreshControl performSelector:@selector(endRefreshing)];
        }
        if (error) {
            if (![self currentArray].count) {
                self.emptyLabel.text = error.localizedDescription;
                self.emptyLabel.hidden = NO;
            }
            return;
        }
        NSMutableArray *target = (idx == 0) ? self.myAlbums : self.sharedAlbums;
        [target removeAllObjects];
        if (albums.count) [target addObjectsFromArray:albums];
        self.emptyLabel.hidden = (target.count > 0);
        if (!target.count) self.emptyLabel.text = (idx == 0) ? L(@"No personal albums yet.") : L(@"No albums shared with you.");
        [self.tableView reloadData];
    };

    if (idx == 0) [[OGClient shared] fetchMyAlbumsWithCompletion:done];
    else [[OGClient shared] fetchSharedAlbumsWithCompletion:done];
}

- (void)onCreateAlbum
{
    UIAlertView *av = [[UIAlertView alloc] initWithTitle:L(@"New Album")
                                                 message:L(@"Enter album title:")
                                                delegate:self
                                       cancelButtonTitle:L(@"Cancel")
                                       otherButtonTitles:L(@"Create"), nil];
    av.alertViewStyle = UIAlertViewStylePlainTextInput;
    [av show];
}

- (void)alertView:(UIAlertView *)alertView clickedButtonAtIndex:(NSInteger)buttonIndex
{
    if (buttonIndex == 1) {
        NSString *name = [alertView textFieldAtIndex:0].text;
        [[OGClient shared] createAlbumNamed:name completion:^(OGAlbum *album, NSError *error) {
            if (error) {
                [TNUtils alertWithTitle:L(@"Create Album") message:error.localizedDescription];
                return;
            }
            [self.segControl setSelectedSegmentIndex:0];
            [self onReload];
        }];
    }
}

#pragma mark - Table DataSource

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section
{
    return [self currentArray].count;
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath
{
    return 72.0f;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath
{
    static NSString *cid = @"AlbumCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:cid];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:cid];
        cell.backgroundColor = [OGTheme obsidianBg];
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        cell.selectedBackgroundView = [[UIView alloc] initWithFrame:cell.bounds];
        cell.selectedBackgroundView.backgroundColor = [OGTheme cardBg];

        UIImageView *av = [[UIImageView alloc] initWithFrame:CGRectMake(10, 8, 56, 56)];
        av.tag = 301;
        av.contentMode = UIViewContentModeScaleAspectFill;
        av.clipsToBounds = YES;
        av.layer.cornerRadius = 7.0f;
        av.layer.borderColor = [OGTheme hairline].CGColor;
        av.layer.borderWidth = 1.0f;
        [cell.contentView addSubview:av];

        UILabel *titleLbl = [[UILabel alloc] initWithFrame:CGRectMake(76, 12, 200, 22)];
        titleLbl.tag = 302;
        titleLbl.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        titleLbl.backgroundColor = [UIColor clearColor];
        titleLbl.font = [UIFont boldSystemFontOfSize:15.0f];
        titleLbl.textColor = [OGTheme textPrimary];
        [cell.contentView addSubview:titleLbl];

        UILabel *subLbl = [[UILabel alloc] initWithFrame:CGRectMake(76, 36, 200, 20)];
        subLbl.tag = 303;
        subLbl.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        subLbl.backgroundColor = [UIColor clearColor];
        subLbl.font = [UIFont systemFontOfSize:12.0f];
        subLbl.textColor = [OGTheme goldLight];
        [cell.contentView addSubview:subLbl];
    }

    OGAlbum *alb = [[self currentArray] objectAtIndex:indexPath.row];
    UIImageView *av = (UIImageView *)[cell.contentView viewWithTag:301];
    UILabel *titleLbl = (UILabel *)[cell.contentView viewWithTag:302];
    UILabel *subLbl = (UILabel *)[cell.contentView viewWithTag:303];

    [[OGMediaCache shared] setImageForImageView:av url:alb.coverUrl placeholder:[OGTheme tilePlaceholderImage]];
    titleLbl.text = alb.albumName.length ? alb.albumName : [NSString stringWithFormat:@"Album #%lld", alb.albumId];
    NSString *owner = alb.isMine ? L(@"Personal") : (alb.ownerName.length ? alb.ownerName : [NSString stringWithFormat:@"ID %lld", alb.ownerProfileId]);
    subLbl.text = [NSString stringWithFormat:@"%@ • %ld photos, %ld videos", owner, (long)alb.imageCount, (long)alb.videoCount];
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath
{
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    OGAlbum *alb = [[self currentArray] objectAtIndex:indexPath.row];
    OGAlbumDetailViewController *vc = [[OGAlbumDetailViewController alloc] init];
    vc.album = alb;
    [self.navigationController pushViewController:vc animated:YES];
}

- (BOOL)tableView:(UITableView *)tableView canEditRowAtIndexPath:(NSIndexPath *)indexPath
{
    return (self.segControl.selectedSegmentIndex == 0);
}

- (void)tableView:(UITableView *)tableView commitEditingStyle:(UITableViewCellEditingStyle)editingStyle forRowAtIndexPath:(NSIndexPath *)indexPath
{
    if (editingStyle == UITableViewCellEditingStyleDelete && self.segControl.selectedSegmentIndex == 0) {
        OGAlbum *alb = [self.myAlbums objectAtIndex:indexPath.row];
        [[OGClient shared] deleteAlbumId:alb.albumId completion:^(NSError *error) {
            if (!error) {
                [self.myAlbums removeObject:alb];
                [self.tableView reloadData];
            } else {
                [TNUtils alertWithTitle:L(@"Delete Album") message:error.localizedDescription];
            }
        }];
    }
}

@end
