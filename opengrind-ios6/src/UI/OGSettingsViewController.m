#import "OGSettingsViewController.h"
#import "OGProfileViewController.h"
#import "OGAlbumsViewController.h"
#import "OGTheme.h"
#import "OGCommon.h"
#import "OGAuth.h"
#import "OGClient.h"
#import "OGMediaCache.h"
#import "TNSettings.h"
#import "TNUtils.h"
#import <QuartzCore/QuartzCore.h>

#pragma mark - Multi / Single Choice Option Picker

@interface OGOptionPickerVC : UITableViewController
@property (nonatomic, copy) NSString *pickerTitle;
@property (nonatomic, strong) NSArray *optionIDs;
@property (nonatomic, strong) NSArray *optionNames;
@property (nonatomic) BOOL multiSelect;
@property (nonatomic, strong) NSMutableArray *selectedIDs;
@property (nonatomic, copy) void (^onDone)(NSArray *selected);
@end

@implementation OGOptionPickerVC

- (void)viewDidLoad
{
    [super viewDidLoad];
    self.title = self.pickerTitle ?: L(@"Select");
    [OGTheme styleTableView:self.tableView];
    if ([self respondsToSelector:@selector(setEdgesForExtendedLayout:)]) {
        [self setValue:@(0) forKey:@"edgesForExtendedLayout"];
    }
    if (self.multiSelect) {
        self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemDone
                                                                                               target:self
                                                                                               action:@selector(onFinish)];
    }
}

- (void)onFinish
{
    if (self.onDone) self.onDone([self.selectedIDs copy]);
    [self.navigationController popViewControllerAnimated:YES];
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section
{
    return self.optionIDs.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath
{
    static NSString *cid = @"OptCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:cid];
    if (!cell) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:cid];
    cell.backgroundColor = [OGTheme cardBg];
    cell.textLabel.textColor = [OGTheme textPrimary];
    NSNumber *oid = [self.optionIDs objectAtIndex:indexPath.row];
    NSString *name = [self.optionNames objectAtIndex:indexPath.row];
    cell.textLabel.text = name;
    BOOL checked = [self.selectedIDs containsObject:oid];
    cell.accessoryType = checked ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;
    if (checked) cell.textLabel.textColor = [OGTheme goldLight];
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath
{
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    NSNumber *oid = [self.optionIDs objectAtIndex:indexPath.row];
    if (self.multiSelect) {
        if ([self.selectedIDs containsObject:oid]) [self.selectedIDs removeObject:oid];
        else [self.selectedIDs addObject:oid];
        [tableView reloadRowsAtIndexPaths:@[indexPath] withRowAnimation:UITableViewRowAnimationNone];
    } else {
        if (self.onDone) self.onDone(@[oid]);
        [self.navigationController popViewControllerAnimated:YES];
    }
}

@end

#pragma mark - Full Profile Editor

@interface OGEditProfileViewController : UITableViewController <UIAlertViewDelegate, UIImagePickerControllerDelegate, UINavigationControllerDelegate>
@property (nonatomic) NSInteger promptKind; // 1 name, 2 about, 3 age, 4 heightCm, 5 weightKg, 6 insta, 7 twitter
@end

@implementation OGEditProfileViewController

- (void)dealloc { [[NSNotificationCenter defaultCenter] removeObserver:self]; }

- (void)viewDidLoad
{
    [super viewDidLoad];
    self.title = L(@"Edit Profile");
    [OGTheme styleTableView:self.tableView];
    if ([self respondsToSelector:@selector(setEdgesForExtendedLayout:)]) {
        [self setValue:@(0) forKey:@"edgesForExtendedLayout"];
    }
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(onReload) name:OGProfileUpdatedNotification object:nil];
    [[OGClient shared] fetchMyProfileWithCompletion:nil];
}

- (void)onReload { [self.tableView reloadData]; }

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView { return 3; }

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section
{
    if (section == 0) return 7; // Photo, Name, About, Age, Height, Weight, Instagram/Twitter
    if (section == 1) return 3; // Show Age, Show Distance, Accept NSFW
    return 8;                   // Position, Body Type, Relationship, Ethnicity, HIV Status, Looking For, Tribes, Meet At
}

- (CGFloat)tableView:(UITableView *)tableView heightForHeaderInSection:(NSInteger)section { return 28.0f; }

- (UIView *)tableView:(UITableView *)tableView viewForHeaderInSection:(NSInteger)section
{
    NSArray *t = @[L(@"Identity & Photos"), L(@"Display Toggles"), L(@"Attributes & Tags")];
    return [OGTheme styledSectionHeaderWithTitle:[t objectAtIndex:section] width:tableView.bounds.size.width];
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath
{
    static NSString *cid = @"EditProfCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:cid];
    if (!cell) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:cid];
    cell.backgroundColor = [OGTheme cardBg];
    cell.textLabel.textColor = [OGTheme textPrimary];
    cell.detailTextLabel.textColor = [OGTheme goldLight];
    cell.detailTextLabel.text = nil;
    cell.accessoryView = nil;
    cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    cell.selectionStyle = UITableViewCellSelectionStyleGray;

    OGProfile *me = [OGClient shared].myProfile;

    if (indexPath.section == 0) {
        if (indexPath.row == 0) {
            cell.textLabel.text = L(@"Upload Primary Photo");
            cell.textLabel.textColor = [OGTheme gold];
        } else if (indexPath.row == 1) {
            cell.textLabel.text = L(@"Display Name");
            cell.detailTextLabel.text = me.displayName ?: @"—";
        } else if (indexPath.row == 2) {
            cell.textLabel.text = L(@"About Me");
            cell.detailTextLabel.text = me.aboutMe.length ? [TNUtils truncate:me.aboutMe to:22] : @"—";
        } else if (indexPath.row == 3) {
            cell.textLabel.text = L(@"Age");
            cell.detailTextLabel.text = me.age > 0 ? [NSString stringWithFormat:@"%ld", (long)me.age] : @"—";
        } else if (indexPath.row == 4) {
            cell.textLabel.text = L(@"Height (cm)");
            cell.detailTextLabel.text = me.heightCm > 0 ? [NSString stringWithFormat:@"%.0f cm", me.heightCm] : @"—";
        } else if (indexPath.row == 5) {
            cell.textLabel.text = L(@"Weight (kg)");
            cell.detailTextLabel.text = me.weightGrams > 0 ? [NSString stringWithFormat:@"%.1f kg", me.weightGrams / 1000.0] : @"—";
        } else {
            cell.textLabel.text = L(@"Instagram / X Handles");
            cell.detailTextLabel.text = me.instagramId.length ? [@"@" stringByAppendingString:me.instagramId] : (me.twitterId.length ? [@"@" stringByAppendingString:me.twitterId] : @"—");
        }
        return cell;
    }

    if (indexPath.section == 1) {
        cell.accessoryType = UITableViewCellAccessoryNone;
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        UISwitch *sw = [[UISwitch alloc] initWithFrame:CGRectZero];
        if ([sw respondsToSelector:@selector(setOnTintColor:)]) sw.onTintColor = [OGTheme gold];
        sw.tag = indexPath.row;
        [sw addTarget:self action:@selector(onToggle:) forControlEvents:UIControlEventValueChanged];
        cell.accessoryView = sw;
        if (indexPath.row == 0) { cell.textLabel.text = L(@"Show Age"); sw.on = me.showAge; }
        else if (indexPath.row == 1) { cell.textLabel.text = L(@"Show Distance"); sw.on = me.showDistance; }
        else { cell.textLabel.text = L(@"Accept NSFW Pics"); sw.on = (me.acceptNSFWPics > 0); }
        return cell;
    }

    if (indexPath.row == 0) {
        cell.textLabel.text = L(@"Position");
        cell.detailTextLabel.text = [OGProfile positionName:me.sexualPosition] ?: @"—";
    } else if (indexPath.row == 1) {
        cell.textLabel.text = L(@"Body Type");
        cell.detailTextLabel.text = [OGProfile bodyTypeName:me.bodyType] ?: @"—";
    } else if (indexPath.row == 2) {
        cell.textLabel.text = L(@"Relationship");
        cell.detailTextLabel.text = [OGProfile relationshipName:me.relationshipStatus] ?: @"—";
    } else if (indexPath.row == 3) {
        cell.textLabel.text = L(@"Ethnicity");
        cell.detailTextLabel.text = [OGProfile ethnicityName:me.ethnicity] ?: @"—";
    } else if (indexPath.row == 4) {
        cell.textLabel.text = L(@"HIV Status");
        cell.detailTextLabel.text = [OGProfile hivStatusName:me.hivStatus] ?: @"—";
    } else if (indexPath.row == 5) {
        cell.textLabel.text = L(@"Looking For");
        cell.detailTextLabel.text = [NSString stringWithFormat:@"%lu %@", (unsigned long)me.lookingFor.count, L(@"selected")];
    } else if (indexPath.row == 6) {
        cell.textLabel.text = L(@"Tribes");
        cell.detailTextLabel.text = [NSString stringWithFormat:@"%lu %@", (unsigned long)me.tribes.count, L(@"selected")];
    } else {
        cell.textLabel.text = L(@"Meet At");
        cell.detailTextLabel.text = [NSString stringWithFormat:@"%lu %@", (unsigned long)me.meetAt.count, L(@"selected")];
    }
    return cell;
}

- (void)onToggle:(UISwitch *)sw
{
    if (sw.tag == 0) [[OGClient shared] updateMyProfileFields:@{@"showAge": @(sw.on)} completion:nil];
    else if (sw.tag == 1) [[OGClient shared] updateMyProfileFields:@{@"showDistance": @(sw.on)} completion:nil];
    else [[OGClient shared] updateMyProfileFields:@{@"nsfw": @(sw.on ? 2 : 1)} completion:nil];
}

- (void)pushPickerTitle:(NSString *)title ids:(NSArray *)ids nameBlock:(NSString *(^)(NSInteger))nameFn current:(NSArray *)cur multi:(BOOL)multi key:(NSString *)patchKey
{
    NSMutableArray *names = [NSMutableArray arrayWithCapacity:ids.count];
    for (NSNumber *n in ids) [names addObject:(nameFn([n integerValue]) ?: @"")];
    OGOptionPickerVC *vc = [[OGOptionPickerVC alloc] initWithStyle:UITableViewStylePlain];
    vc.pickerTitle = title;
    vc.optionIDs = ids;
    vc.optionNames = names;
    vc.multiSelect = multi;
    vc.selectedIDs = [NSMutableArray arrayWithArray:cur ?: @[]];
    vc.onDone = ^(NSArray *sel) {
        id val = multi ? sel : ([sel firstObject] ?: @0);
        [[OGClient shared] updateMyProfileFields:@{patchKey: val} completion:^(NSError *error) {
            if (error) [TNUtils alertWithTitle:L(@"Profile") message:error.localizedDescription];
            else [self.tableView reloadData];
        }];
    };
    [self.navigationController pushViewController:vc animated:YES];
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath
{
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    OGProfile *me = [OGClient shared].myProfile;
    if (indexPath.section == 0) {
        if (indexPath.row == 0) [self pickPhoto];
        else if (indexPath.row == 1) [self promptField:1 title:L(@"Display Name") val:me.displayName kb:UIKeyboardTypeDefault];
        else if (indexPath.row == 2) [self promptField:2 title:L(@"About Me") val:me.aboutMe kb:UIKeyboardTypeDefault];
        else if (indexPath.row == 3) [self promptField:3 title:L(@"Age") val:(me.age > 0 ? [NSString stringWithFormat:@"%ld", (long)me.age] : @"") kb:UIKeyboardTypeNumberPad];
        else if (indexPath.row == 4) [self promptField:4 title:L(@"Height (cm)") val:(me.heightCm > 0 ? [NSString stringWithFormat:@"%.0f", me.heightCm] : @"") kb:UIKeyboardTypeNumberPad];
        else if (indexPath.row == 5) [self promptField:5 title:L(@"Weight (kg)") val:(me.weightGrams > 0 ? [NSString stringWithFormat:@"%.0f", me.weightGrams / 1000.0] : @"") kb:UIKeyboardTypeNumberPad];
        else [self promptField:6 title:L(@"Instagram Username (or leave empty)") val:me.instagramId kb:UIKeyboardTypeDefault];
        return;
    }

    if (indexPath.section == 2) {
        if (indexPath.row == 0) {
            [self pushPickerTitle:L(@"Position") ids:[OGProfile allPositionIDs] nameBlock:^(NSInteger i){ return [OGProfile positionName:i]; } current:(me.sexualPosition > 0 ? @[@(me.sexualPosition)] : @[]) multi:NO key:@"sexualPosition"];
        } else if (indexPath.row == 1) {
            [self pushPickerTitle:L(@"Body Type") ids:[OGProfile allBodyTypeIDs] nameBlock:^(NSInteger i){ return [OGProfile bodyTypeName:i]; } current:(me.bodyType > 0 ? @[@(me.bodyType)] : @[]) multi:NO key:@"bodyType"];
        } else if (indexPath.row == 2) {
            [self pushPickerTitle:L(@"Relationship") ids:[OGProfile allRelationshipIDs] nameBlock:^(NSInteger i){ return [OGProfile relationshipName:i]; } current:(me.relationshipStatus > 0 ? @[@(me.relationshipStatus)] : @[]) multi:NO key:@"relationshipStatus"];
        } else if (indexPath.row == 3) {
            [self pushPickerTitle:L(@"Ethnicity") ids:[OGProfile allEthnicityIDs] nameBlock:^(NSInteger i){ return [OGProfile ethnicityName:i]; } current:(me.ethnicity > 0 ? @[@(me.ethnicity)] : @[]) multi:NO key:@"ethnicity"];
        } else if (indexPath.row == 4) {
            [self pushPickerTitle:L(@"HIV Status") ids:[OGProfile allHivStatusIDs] nameBlock:^(NSInteger i){ return [OGProfile hivStatusName:i]; } current:(me.hivStatus > 0 ? @[@(me.hivStatus)] : @[]) multi:NO key:@"hivStatus"];
        } else if (indexPath.row == 5) {
            [self pushPickerTitle:L(@"Looking For") ids:[OGProfile allLookingForIDs] nameBlock:^(NSInteger i){ return [OGProfile lookingForName:i]; } current:me.lookingFor multi:YES key:@"lookingFor"];
        } else if (indexPath.row == 6) {
            [self pushPickerTitle:L(@"Tribes") ids:[OGProfile allTribeIDs] nameBlock:^(NSInteger i){ return [OGProfile tribeName:i]; } current:me.tribes multi:YES key:@"grindrTribes"];
        } else {
            [self pushPickerTitle:L(@"Meet At") ids:[OGProfile allMeetAtIDs] nameBlock:^(NSInteger i){ return [OGProfile meetAtName:i]; } current:me.meetAt multi:YES key:@"meetAt"];
        }
    }
}

- (void)promptField:(NSInteger)kind title:(NSString *)title val:(NSString *)val kb:(UIKeyboardType)kb
{
    self.promptKind = kind;
    UIAlertView *av = [[UIAlertView alloc] initWithTitle:title message:nil delegate:self cancelButtonTitle:L(@"Cancel") otherButtonTitles:L(@"Save"), nil];
    av.alertViewStyle = UIAlertViewStylePlainTextInput;
    [av textFieldAtIndex:0].text = val ?: @"";
    [av textFieldAtIndex:0].keyboardType = kb;
    [av show];
}

- (void)alertView:(UIAlertView *)alertView clickedButtonAtIndex:(NSInteger)buttonIndex
{
    if (buttonIndex != 1) return;
    NSString *val = [alertView textFieldAtIndex:0].text ?: @"";
    if (self.promptKind == 1) [[OGClient shared] updateMyProfileFields:@{@"displayName": val} completion:nil];
    else if (self.promptKind == 2) [[OGClient shared] updateMyProfileFields:@{@"aboutMe": val} completion:nil];
    else if (self.promptKind == 3) {
        NSInteger age = [val integerValue];
        if (age >= 18 && age <= 99) [[OGClient shared] updateMyProfileFields:@{@"age": @(age)} completion:nil];
    } else if (self.promptKind == 4) {
        double cm = [val doubleValue];
        if (cm > 50 && cm < 260) [[OGClient shared] updateMyProfileFields:@{@"height": @(cm)} completion:nil];
    } else if (self.promptKind == 5) {
        double kg = [val doubleValue];
        if (kg > 20 && kg < 400) [[OGClient shared] updateMyProfileFields:@{@"weight": @(kg * 1000.0)} completion:nil];
    } else if (self.promptKind == 6) {
        NSString *clean = [val hasPrefix:@"@"] ? [val substringFromIndex:1] : val;
        [[OGClient shared] updateMyProfileFields:@{@"socialNetworks": @{@"instagram": @{@"userId": clean ?: @""}}} completion:nil];
    }
}

- (void)pickPhoto
{
    if (![UIImagePickerController isSourceTypeAvailable:UIImagePickerControllerSourceTypePhotoLibrary]) {
        [TNUtils alertWithTitle:L(@"Photos") message:L(@"Photo library is unavailable.")];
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
    NSData *jpeg = UIImageJPEGRepresentation(img, 0.85f);
    [[OGClient shared] uploadProfilePhotoData:jpeg width:(NSInteger)img.size.width height:(NSInteger)img.size.height completion:^(NSString *mediaHash, NSError *error) {
        if (error || !mediaHash.length) {
            [TNUtils alertWithTitle:L(@"Upload Failed") message:error.localizedDescription ?: L(@"Missing media hash")];
            return;
        }
        [[OGClient shared] updateProfilePhotosPrimary:mediaHash secondary:[OGClient shared].myProfile.mediaHashes completion:^(NSError *updErr) {
            if (updErr) [TNUtils alertWithTitle:L(@"Update Photo") message:updErr.localizedDescription];
            else [TNUtils alertWithTitle:L(@"Updated") message:L(@"Primary photo updated.")];
        }];
    }];
}

- (void)imagePickerControllerDidCancel:(UIImagePickerController *)picker { [picker dismissViewControllerAnimated:YES completion:nil]; }

@end

#pragma mark - Blocked / Hidden Profiles List

@interface OGModerationListVC : UITableViewController
@property (nonatomic) BOOL blockedMode; // YES = Blocked, NO = Hidden
@property (nonatomic, strong) NSMutableArray *profiles;
@end

@implementation OGModerationListVC

- (void)viewDidLoad
{
    [super viewDidLoad];
    self.title = self.blockedMode ? L(@"Blocked Profiles") : L(@"Hidden Profiles");
    [OGTheme styleTableView:self.tableView];
    if ([self respondsToSelector:@selector(setEdgesForExtendedLayout:)]) {
        [self setValue:@(0) forKey:@"edgesForExtendedLayout"];
    }
    self.profiles = [NSMutableArray array];
    [self reloadList];
}

- (void)reloadList
{
    void (^done)(NSArray *, NSError *) = ^(NSArray *items, NSError *error) {
        if (error) {
            [TNUtils alertWithTitle:self.title message:error.localizedDescription];
            return;
        }
        [self.profiles removeAllObjects];
        if (items.count) [self.profiles addObjectsFromArray:items];
        [self.tableView reloadData];
    };
    if (self.blockedMode) [[OGClient shared] fetchBlockedProfilesWithCompletion:done];
    else [[OGClient shared] fetchHiddenProfilesWithCompletion:done];
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section { return self.profiles.count; }
- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath { return 58.0f; }

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath
{
    static NSString *cid = @"ModCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:cid];
    if (!cell) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:cid];
    cell.backgroundColor = [OGTheme cardBg];
    cell.textLabel.textColor = [OGTheme textPrimary];
    cell.detailTextLabel.textColor = [OGTheme gold];
    OGProfile *p = [self.profiles objectAtIndex:indexPath.row];
    cell.textLabel.text = p.displayName.length ? p.displayName : [NSString stringWithFormat:@"ID %lld", p.profileId];
    cell.detailTextLabel.text = self.blockedMode ? L(@"Unblock") : L(@"Unhide");
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath
{
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    OGProfile *p = [self.profiles objectAtIndex:indexPath.row];
    void (^after)(NSError *) = ^(NSError *error) {
        if (error) [TNUtils alertWithTitle:self.title message:error.localizedDescription];
        else {
            [self.profiles removeObject:p];
            [self.tableView reloadData];
        }
    };
    if (self.blockedMode) [[OGClient shared] unblockProfileId:p.profileId completion:after];
    else [[OGClient shared] unhideProfileId:p.profileId completion:after];
}

@end

#pragma mark - Account Privacy Preferences (/v3/me/prefs/settings)

@interface OGAccountPrefsVC : UITableViewController
@property (nonatomic, strong) OGAccountPreferences *prefs;
@end

@implementation OGAccountPrefsVC

- (void)viewDidLoad
{
    [super viewDidLoad];
    self.title = L(@"Account Privacy");
    [OGTheme styleTableView:self.tableView];
    if ([self respondsToSelector:@selector(setEdgesForExtendedLayout:)]) {
        [self setValue:@(0) forKey:@"edgesForExtendedLayout"];
    }
    [[OGClient shared] fetchAccountPreferencesWithCompletion:^(OGAccountPreferences *prefs, NSError *error) {
        if (prefs) {
            self.prefs = prefs;
            [self.tableView reloadData];
        } else if (error) {
            [TNUtils alertWithTitle:L(@"Account Privacy") message:error.localizedDescription];
        }
    }];
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section { return 5; }

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath
{
    static NSString *cid = @"PrefCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:cid];
    if (!cell) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:cid];
    cell.backgroundColor = [OGTheme cardBg];
    cell.textLabel.textColor = [OGTheme textPrimary];
    cell.selectionStyle = UITableViewCellSelectionStyleNone;

    UISwitch *sw = [[UISwitch alloc] initWithFrame:CGRectZero];
    if ([sw respondsToSelector:@selector(setOnTintColor:)]) sw.onTintColor = [OGTheme gold];
    sw.tag = indexPath.row;
    [sw addTarget:self action:@selector(onToggle:) forControlEvents:UIControlEventValueChanged];
    cell.accessoryView = sw;

    NSArray *titles = @[L(@"Approximate Distance"), L(@"Hide From Viewed Me"), L(@"Incognito Mode"), L(@"Opt Out Location Search"), L(@"View Right Now NSFW")];
    cell.textLabel.text = [titles objectAtIndex:indexPath.row];
    BOOL on = NO;
    if (indexPath.row == 0) on = self.prefs.approximateDistance;
    else if (indexPath.row == 1) on = self.prefs.hideViewedMe;
    else if (indexPath.row == 2) on = self.prefs.incognito;
    else if (indexPath.row == 3) on = self.prefs.locationSearchOptOut;
    else on = self.prefs.viewRightNowNsfw;
    sw.on = on;
    return cell;
}

- (void)onToggle:(UISwitch *)sw
{
    NSArray *keys = @[@"approximateDistance", @"hideViewedMe", @"incognito", @"locationSearchOptOut", @"viewRightNowNsfw"];
    NSString *k = [keys objectAtIndex:(NSUInteger)sw.tag];
    [[OGClient shared] updateAccountPreferences:@{k: @(sw.on)} completion:^(NSError *error) {
        if (error) [TNUtils alertWithTitle:L(@"Update Failed") message:error.localizedDescription];
    }];
}

@end

#pragma mark - Main Settings Screen

@interface OGSettingsViewController () <UIAlertViewDelegate>
@end

@implementation OGSettingsViewController

- (void)dealloc
{
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)viewDidLoad
{
    [super viewDidLoad];
    self.title = self.preLoginMode ? L(@"Network & Diagnostics") : L(@"Profile & Settings");
    [OGTheme styleTableView:self.tableView];
    if ([self respondsToSelector:@selector(setEdgesForExtendedLayout:)]) {
        [self setValue:@(0) forKey:@"edgesForExtendedLayout"];
    }

    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(onReload) name:OGProfileUpdatedNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(onReload) name:OGWebSocketStateNotification object:nil];

    if (!self.preLoginMode) {
        [[OGClient shared] fetchMyProfileWithCompletion:nil];
    }
}

- (void)onReload
{
    [self.tableView reloadData];
}

- (NSInteger)logicalSection:(NSInteger)section
{
    return self.preLoginMode ? (section + 1) : section;
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView
{
    return self.preLoginMode ? 4 : 5;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section
{
    switch ([self logicalSection:section]) {
        case 0: return 3; // Edit Full Profile, Preview My Profile, My & Shared Albums
        case 1: return self.preLoginMode ? 4 : 7; // Units, Bypass, Region, Anon Views (+ Account Privacy, Blocked, Hidden)
        case 2: return 4; // Spoofed Device, Tier/WS, Rotate Identity, Test TLS 1.3
        case 3: return 3; // Verify TLS, API Base URL, Clear Cache
        case 4: return self.preLoginMode ? 1 : 2;
        default: return 0;
    }
}

- (CGFloat)tableView:(UITableView *)tableView heightForHeaderInSection:(NSInteger)section
{
    return 28.0f;
}

- (UIView *)tableView:(UITableView *)tableView viewForHeaderInSection:(NSInteger)section
{
    NSArray *titles = @[L(@"My Profile & Media"), L(@"Preferences & Safety"), L(@"Device Fingerprint"), L(@"Network & Cache"), L(@"Account & Legal")];
    return [OGTheme styledSectionHeaderWithTitle:[titles objectAtIndex:[self logicalSection:section]] width:tableView.bounds.size.width];
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath
{
    static NSString *cid = @"SettingsCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:cid];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:cid];
    }
    cell.backgroundColor = [OGTheme cardBg];
    cell.textLabel.textColor = [OGTheme textPrimary];
    cell.textLabel.font = [UIFont systemFontOfSize:15.0f];
    cell.textLabel.numberOfLines = 1;
    [OGTheme setAlignment:UITextAlignmentLeft onLabel:cell.textLabel];
    cell.detailTextLabel.textColor = [OGTheme goldLight];
    cell.detailTextLabel.font = [UIFont systemFontOfSize:13.0f];
    cell.detailTextLabel.text = nil;
    cell.accessoryView = nil;
    cell.accessoryType = UITableViewCellAccessoryNone;
    cell.selectionStyle = UITableViewCellSelectionStyleGray;

    NSInteger sec = [self logicalSection:indexPath.section];
    OGProfile *me = [OGClient shared].myProfile;
    OGAuth *auth = [OGAuth shared];

    if (sec == 0) {
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        if (indexPath.row == 0) {
            cell.textLabel.text = L(@"Edit Profile");
            cell.detailTextLabel.text = me.displayName ?: L(@"All Fields");
        } else if (indexPath.row == 1) {
            cell.textLabel.text = L(@"Preview My Profile");
        } else {
            cell.textLabel.text = L(@"Albums (Mine & Shared)");
            cell.textLabel.textColor = [OGTheme gold];
        }
        return cell;
    }

    if (sec == 1) {
        if (indexPath.row == 0 || indexPath.row == 1 || indexPath.row == 3) {
            cell.selectionStyle = UITableViewCellSelectionStyleNone;
            UISwitch *sw = [[UISwitch alloc] initWithFrame:CGRectZero];
            if ([sw respondsToSelector:@selector(setOnTintColor:)]) sw.onTintColor = [OGTheme gold];
            sw.tag = 100 + indexPath.row;
            [sw addTarget:self action:@selector(onSwitch:) forControlEvents:UIControlEventValueChanged];
            cell.accessoryView = sw;
            if (indexPath.row == 0) {
                cell.textLabel.text = L(@"Imperial Units (ft/mi)");
                sw.on = [TNSettings useImperialUnits];
            } else if (indexPath.row == 1) {
                cell.textLabel.text = L(@"Auth Bypass Geohash");
                sw.on = [TNSettings enableBypassGeohash];
            } else {
                cell.textLabel.text = L(@"Anonymous Profile Views");
                sw.on = [TNSettings anonymousMode];
            }
        } else if (indexPath.row == 2) {
            cell.textLabel.text = L(@"Bypass Region");
            cell.detailTextLabel.text = [[[TNSettings bypassRegion] lowercaseString] isEqualToString:@"nigeria"] ? @"Nigeria (Abuja)" : @"Honduras (Tegucigalpa)";
        } else if (indexPath.row == 4) {
            cell.textLabel.text = L(@"Account Privacy Settings");
            cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        } else if (indexPath.row == 5) {
            cell.textLabel.text = L(@"Blocked Profiles");
            cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        } else {
            cell.textLabel.text = L(@"Hidden Profiles");
            cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        }
        return cell;
    }

    if (sec == 2) {
        if (indexPath.row == 0) {
            cell.selectionStyle = UITableViewCellSelectionStyleNone;
            cell.textLabel.text = L(@"Spoofed Device");
            cell.detailTextLabel.text = [NSString stringWithFormat:@"%@ (%@)", auth.deviceIdentity.deviceModel, auth.deviceIdentity.os];
        } else if (indexPath.row == 1) {
            cell.selectionStyle = UITableViewCellSelectionStyleNone;
            cell.textLabel.text = L(@"Tier / Realtime");
            cell.detailTextLabel.text = [NSString stringWithFormat:@"%@ • %@", auth.role, [OGClient shared].webSocketConnected ? L(@"WS Live") : L(@"Offline")];
        } else if (indexPath.row == 2) {
            cell.textLabel.text = L(@"Rotate Device Identity");
            cell.detailTextLabel.text = [TNUtils truncate:auth.deviceIdentity.deviceId to:8];
        } else {
            cell.textLabel.text = L(@"Test TLS 1.3 & Server");
            cell.textLabel.textColor = [OGTheme gold];
        }
        return cell;
    }

    if (sec == 3) {
        if (indexPath.row == 0) {
            cell.selectionStyle = UITableViewCellSelectionStyleNone;
            cell.textLabel.text = L(@"Verify TLS Certificates");
            UISwitch *sw = [[UISwitch alloc] initWithFrame:CGRectZero];
            if ([sw respondsToSelector:@selector(setOnTintColor:)]) sw.onTintColor = [OGTheme gold];
            sw.tag = 200;
            sw.on = [TNSettings verifyTLS];
            [sw addTarget:self action:@selector(onSwitch:) forControlEvents:UIControlEventValueChanged];
            cell.accessoryView = sw;
        } else if (indexPath.row == 1) {
            cell.textLabel.text = L(@"API Base URL");
            cell.detailTextLabel.text = [TNUtils truncate:[TNSettings apiBaseURL] to:28];
        } else {
            cell.textLabel.text = L(@"Clear Media Cache");
            cell.detailTextLabel.text = [TNUtils formatFileSize:[[OGMediaCache shared] diskCacheSizeBytes]];
        }
        return cell;
    }

    // sec == 4
    if (indexPath.row == 0) {
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        cell.textLabel.font = [UIFont systemFontOfSize:12.0f];
        cell.textLabel.textColor = [OGTheme textSecondary];
        cell.textLabel.numberOfLines = 0;
        cell.textLabel.text = [NSString stringWithFormat:@"OGrind v%@ — %@", [TNUtils appVersion], L(@"Independent client. Not affiliated with or endorsed by any third-party service.")];
    } else {
        cell.textLabel.text = L(@"Sign Out");
        cell.textLabel.textColor = [OGTheme dangerRed];
        [OGTheme setAlignment:UITextAlignmentCenter onLabel:cell.textLabel];
    }
    return cell;
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath
{
    if ([self logicalSection:indexPath.section] == 4 && indexPath.row == 0) return 58.0f;
    return 46.0f;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath
{
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    NSInteger sec = [self logicalSection:indexPath.section];
    OGProfile *me = [OGClient shared].myProfile;

    if (sec == 0) {
        if (indexPath.row == 0) {
            OGEditProfileViewController *vc = [[OGEditProfileViewController alloc] initWithStyle:UITableViewStyleGrouped];
            [self.navigationController pushViewController:vc animated:YES];
        } else if (indexPath.row == 1 && me) {
            OGProfileViewController *vc = [[OGProfileViewController alloc] init];
            vc.profile = me;
            vc.profileId = me.profileId;
            [self.navigationController pushViewController:vc animated:YES];
        } else if (indexPath.row == 2) {
            OGAlbumsViewController *vc = [[OGAlbumsViewController alloc] init];
            [self.navigationController pushViewController:vc animated:YES];
        }
        return;
    }

    if (sec == 1) {
        if (indexPath.row == 2) {
            NSString *cur = [[TNSettings bypassRegion] lowercaseString];
            [TNSettings setBypassRegion:([cur isEqualToString:@"nigeria"] ? @"honduras" : @"nigeria")];
            [TNSettings save];
            [self.tableView reloadData];
        } else if (indexPath.row == 4) {
            OGAccountPrefsVC *vc = [[OGAccountPrefsVC alloc] initWithStyle:UITableViewStyleGrouped];
            [self.navigationController pushViewController:vc animated:YES];
        } else if (indexPath.row == 5) {
            OGModerationListVC *vc = [[OGModerationListVC alloc] initWithStyle:UITableViewStylePlain];
            vc.blockedMode = YES;
            [self.navigationController pushViewController:vc animated:YES];
        } else if (indexPath.row == 6) {
            OGModerationListVC *vc = [[OGModerationListVC alloc] initWithStyle:UITableViewStylePlain];
            vc.blockedMode = NO;
            [self.navigationController pushViewController:vc animated:YES];
        }
        return;
    }

    if (sec == 2) {
        if (indexPath.row == 2) {
            [[OGAuth shared] rotateDeviceIdentity];
            [self.tableView reloadData];
        } else if (indexPath.row == 3) {
            [[OGClient shared] fetchAssignmentsWithCompletion:^(NSDictionary *assignments, NSError *error) {
                if (error) {
                    [TNUtils alertWithTitle:L(@"Server Test Failed") message:error.localizedDescription];
                } else {
                    NSString *rc = OGStr([assignments objectForKey:@"recaptcha_first_party"]) ?: @"ok";
                    [TNUtils alertWithTitle:L(@"TLS 1.3 OK") message:[NSString stringWithFormat:@"Reachable via Mbed TLS 3.6.7 (recaptcha_first_party=%@, %lu flags)", rc, (unsigned long)assignments.count]];
                }
            }];
        }
        return;
    }

    if (sec == 3) {
        if (indexPath.row == 1) {
            UIAlertView *av = [[UIAlertView alloc] initWithTitle:L(@"API Base URL") message:nil delegate:self cancelButtonTitle:L(@"Cancel") otherButtonTitles:L(@"Save"), nil];
            av.alertViewStyle = UIAlertViewStylePlainTextInput;
            [av textFieldAtIndex:0].text = [TNSettings apiBaseURL];
            [av textFieldAtIndex:0].keyboardType = UIKeyboardTypeURL;
            [av show];
        } else if (indexPath.row == 2) {
            [[OGMediaCache shared] clearCache];
            [self.tableView reloadData];
        }
        return;
    }

    if (sec == 4 && indexPath.row == 1) {
        [[OGClient shared] disconnectWebSocket];
        [[OGAuth shared] logout];
    }
}

- (void)onSwitch:(UISwitch *)sw
{
    if (sw.tag == 100) [TNSettings setUseImperialUnits:sw.on];
    else if (sw.tag == 101) [TNSettings setEnableBypassGeohash:sw.on];
    else if (sw.tag == 103) [TNSettings setAnonymousMode:sw.on];
    else if (sw.tag == 200) [TNSettings setVerifyTLS:sw.on];
    [TNSettings save];
}

- (void)alertView:(UIAlertView *)alertView clickedButtonAtIndex:(NSInteger)buttonIndex
{
    if (buttonIndex == 1) {
        NSString *val = [alertView textFieldAtIndex:0].text ?: @"";
        if (val.length > 8) {
            [TNSettings setApiBaseURL:val];
            [TNSettings save];
            [self.tableView reloadData];
        }
    }
}

@end
