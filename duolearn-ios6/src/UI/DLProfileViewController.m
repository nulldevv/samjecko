#import "DLProfileViewController.h"
#import "DLUserProgress.h"
#import "DLDuolingoClient.h"
#import "DLLocalization.h"
#import "DLIcons.h"
#import <QuartzCore/QuartzCore.h>

typedef NS_ENUM(NSInteger, DLAlertMode) {
    DLAlertModeNone = 0,
    DLAlertModeLogin,
    DLAlertModeSyncUsername,
    DLAlertModeLogoutConfirm
};

@interface DLProfileViewController () <UIAlertViewDelegate, UIActionSheetDelegate, UITableViewDataSource, UITableViewDelegate>

@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) UIView *profileHeaderView;
@property (nonatomic, strong) UILabel *nameLabel;
@property (nonatomic, strong) UILabel *usernameLabel;
@property (nonatomic, strong) UILabel *authStatusLabel;
@property (nonatomic, strong) UIActivityIndicatorView *spinner;
@property (nonatomic, assign) DLAlertMode activeAlertMode;
@property (nonatomic, strong) NSArray *leaderboardEntries;
@property (nonatomic, copy) NSString *leagueName;

@end

@implementation DLProfileViewController

- (void)viewDidLoad {
    [super viewDidLoad];

    self.title = DLLocalized(@"tab_profile");
    [DLIcons styleAquaNavigationBar:self.navigationController.navigationBar];
    self.view.backgroundColor = [DLIcons aquaPinstripeBackgroundColor];
    self.leaderboardEntries = @[];
    self.leagueName = @"Bronze League";

    UIBarButtonItem *accountBtn = [[UIBarButtonItem alloc] initWithTitle:DLLocalized(@"account_btn")
                                                                   style:UIBarButtonItemStyleBordered
                                                                  target:self
                                                                  action:@selector(accountButtonTapped)];
    self.navigationItem.rightBarButtonItem = accountBtn;

    self.tableView = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStyleGrouped];
    self.tableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.tableView.backgroundColor = [UIColor clearColor];
    self.tableView.backgroundView = nil;
    self.tableView.dataSource = self;
    self.tableView.delegate = self;
    [self.view addSubview:self.tableView];

    self.spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleGray];
    self.spinner.center = CGPointMake(self.view.bounds.size.width / 2.0, 100);
    self.spinner.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin;
    self.spinner.hidesWhenStopped = YES;
    [self.view addSubview:self.spinner];

    [self setupHeaderView];
    [self loadLeaderboard];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    self.title = DLLocalized(@"tab_profile");
    self.navigationItem.rightBarButtonItem.title = DLLocalized(@"account_btn");
    [self setupHeaderView];
    [self.tableView reloadData];
}

- (void)loadLeaderboard {
    [[DLDuolingoClient sharedClient] fetchLeaderboardWithCompletion:^(NSArray *rankings, NSString *leagueName, NSError *error) {
        if (rankings.count > 0) {
            self.leaderboardEntries = [rankings subarrayWithRange:NSMakeRange(0, MIN((NSUInteger)10, rankings.count))];
        }
        if (leagueName.length > 0) self.leagueName = leagueName;
        [self.tableView reloadData];
    }];
}

- (void)setupHeaderView {
    DLUserProgress *prog = [DLUserProgress sharedProgress];

    self.profileHeaderView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, self.view.bounds.size.width, 210)];
    self.profileHeaderView.backgroundColor = [UIColor whiteColor];

    UIView *avatarCircle = [[UIView alloc] initWithFrame:CGRectMake((self.view.bounds.size.width - 66) / 2.0, 12, 66, 66)];
    avatarCircle.layer.cornerRadius = 33.0;
    avatarCircle.backgroundColor = [UIColor colorWithRed:0.88 green:0.96 blue:0.82 alpha:1.0];
    avatarCircle.layer.borderColor = [UIColor colorWithRed:0.35 green:0.75 blue:0.1 alpha:1.0].CGColor;
    avatarCircle.layer.borderWidth = 3.0;

    UIImageView *mascotIv = [[UIImageView alloc] initWithImage:[DLIcons mascotIcon:CGSizeMake(44, 44)]];
    mascotIv.frame = CGRectMake(11, 11, 44, 44);
    [avatarCircle addSubview:mascotIv];
    [self.profileHeaderView addSubview:avatarCircle];

    self.nameLabel = [[UILabel alloc] initWithFrame:CGRectMake(20, 82, self.view.bounds.size.width - 40, 22)];
    self.nameLabel.text = prog.duolingoDisplayName.length > 0 ? prog.duolingoDisplayName : @"LingoLearn Student";
    self.nameLabel.font = [UIFont boldSystemFontOfSize:18.0];
    self.nameLabel.textColor = [UIColor colorWithRed:0.2 green:0.2 blue:0.2 alpha:1.0];
    self.nameLabel.textAlignment = (NSTextAlignment)1;
    [self.profileHeaderView addSubview:self.nameLabel];

    self.usernameLabel = [[UILabel alloc] initWithFrame:CGRectMake(20, 104, self.view.bounds.size.width - 40, 18)];
    if (prog.duolingoUsername.length > 0) {
        self.usernameLabel.text = [NSString stringWithFormat:@"@%@", prog.duolingoUsername];
    } else if (prog.duolingoUserId.length > 0) {
        self.usernameLabel.text = [NSString stringWithFormat:@"ID: %@", prog.duolingoUserId];
    } else {
        self.usernameLabel.text = @"Nepřihlášen";
    }
    self.usernameLabel.font = [UIFont systemFontOfSize:13.0];
    self.usernameLabel.textColor = [UIColor darkGrayColor];
    self.usernameLabel.textAlignment = (NSTextAlignment)1;
    [self.profileHeaderView addSubview:self.usernameLabel];

    self.authStatusLabel = [[UILabel alloc] initWithFrame:CGRectMake(20, 122, self.view.bounds.size.width - 40, 16)];
    if (prog.duolingoJwtToken.length > 0) {
        self.authStatusLabel.text = @"Připojeno k serveru (JWT aktivní)";
        self.authStatusLabel.textColor = [UIColor colorWithRed:0.15 green:0.65 blue:0.1 alpha:1.0];
    } else if (prog.isDuolingoConnected) {
        self.authStatusLabel.text = @"Synchronizovaný veřejný profil";
        self.authStatusLabel.textColor = [UIColor colorWithRed:0.2 green:0.5 blue:0.8 alpha:1.0];
    } else {
        self.authStatusLabel.text = @"Klepni na Účet pro přihlášení";
        self.authStatusLabel.textColor = [UIColor grayColor];
    }
    self.authStatusLabel.font = [UIFont boldSystemFontOfSize:11.0];
    self.authStatusLabel.textAlignment = (NSTextAlignment)1;
    [self.profileHeaderView addSubview:self.authStatusLabel];

    CGFloat colW = self.view.bounds.size.width / 4.0;
    NSArray *stats = @[
        @{@"img": [DLIcons flameIcon:CGSizeMake(14, 14)], @"val": [NSString stringWithFormat:@"%ld", (long)prog.streak], @"lbl": @"Streak"},
        @{@"img": [DLIcons crownIcon:CGSizeMake(14, 14)], @"val": [NSString stringWithFormat:@"%ld", (long)prog.xp], @"lbl": @"Celkem XP"},
        @{@"img": [DLIcons crownIcon:CGSizeMake(14, 14)], @"val": [NSString stringWithFormat:@"%lu", (unsigned long)prog.skillCrowns.count], @"lbl": @"Korunky"},
        @{@"img": [DLIcons gemIcon:CGSizeMake(14, 14)], @"val": [NSString stringWithFormat:@"%ld", (long)prog.lingots], @"lbl": @"Drahokamy"}
    ];

    for (NSInteger i = 0; i < 4; i++) {
        NSDictionary *dict = stats[i];
        CGFloat x = i * colW;

        UIImageView *iv = [[UIImageView alloc] initWithImage:dict[@"img"]];
        iv.frame = CGRectMake(x + 12, 149, 14, 14);
        [self.profileHeaderView addSubview:iv];

        UILabel *statVal = [[UILabel alloc] initWithFrame:CGRectMake(x + 28, 146, colW - 30, 20)];
        statVal.text = dict[@"val"];
        statVal.font = [UIFont boldSystemFontOfSize:14.0];
        statVal.textColor = [UIColor colorWithRed:0.2 green:0.25 blue:0.3 alpha:1.0];
        [self.profileHeaderView addSubview:statVal];

        UILabel *statLbl = [[UILabel alloc] initWithFrame:CGRectMake(x, 166, colW, 16)];
        statLbl.text = dict[@"lbl"];
        statLbl.font = [UIFont systemFontOfSize:11.0];
        statLbl.textAlignment = (NSTextAlignment)1;
        statLbl.textColor = [UIColor grayColor];
        [self.profileHeaderView addSubview:statLbl];
    }

    UIView *sep = [[UIView alloc] initWithFrame:CGRectMake(0, 209, self.view.bounds.size.width, 1)];
    sep.backgroundColor = [UIColor colorWithWhite:0.85 alpha:1.0];
    [self.profileHeaderView addSubview:sep];

    self.tableView.tableHeaderView = self.profileHeaderView;
}

- (void)accountButtonTapped {
    UIActionSheet *sheet = [[UIActionSheet alloc] initWithTitle:@"Účet & Synchronizace"
                                                       delegate:self
                                              cancelButtonTitle:@"Zrušit"
                                         destructiveButtonTitle:@"Odhlásit se"
                                              otherButtonTitles:@"Přihlásit se (jméno + heslo)", @"Synchronizovat veřejný profil (@jméno)", @"Obnovit data ze serveru", nil];
    [sheet showFromTabBar:self.tabBarController.tabBar];
}

- (void)actionSheet:(UIActionSheet *)actionSheet clickedButtonAtIndex:(NSInteger)buttonIndex {
    if (buttonIndex == actionSheet.cancelButtonIndex) return;
    if (buttonIndex == 0) {
        [[DLDuolingoClient sharedClient] logout];
        [self setupHeaderView];
        [self.tableView reloadData];
    } else if (buttonIndex == 1) {
        [self showLoginPrompt];
    } else if (buttonIndex == 2) {
        [self showSyncUsernamePrompt];
    } else if (buttonIndex == 3) {
        [self performSync];
    }
}

- (void)showLoginPrompt {
    self.activeAlertMode = DLAlertModeLogin;
    UIAlertView *alert = [[UIAlertView alloc] initWithTitle:@"Přihlášení k účtu"
                                                    message:@"Zadej e-mail/uživatelské jméno a heslo:"
                                                   delegate:self
                                          cancelButtonTitle:@"Zrušit"
                                          otherButtonTitles:@"Přihlásit", nil];
    alert.alertViewStyle = UIAlertViewStyleLoginAndPasswordInput;
    UITextField *userField = [alert textFieldAtIndex:0];
    userField.placeholder = @"Jméno nebo e-mail";
    userField.text = [DLUserProgress sharedProgress].duolingoUsername;
    userField.autocapitalizationType = UITextAutocapitalizationTypeNone;
    userField.autocorrectionType = UITextAutocorrectionTypeNo;

    UITextField *passField = [alert textFieldAtIndex:1];
    passField.placeholder = @"Heslo";
    [alert show];
}

- (void)showSyncUsernamePrompt {
    self.activeAlertMode = DLAlertModeSyncUsername;
    UIAlertView *alert = [[UIAlertView alloc] initWithTitle:@"Veřejný profil"
                                                    message:@"Zadej své uživatelské jméno pro načtení tvých kurzů, XP a streaku:"
                                                   delegate:self
                                          cancelButtonTitle:@"Zrušit"
                                          otherButtonTitles:@"Načíst", nil];
    alert.alertViewStyle = UIAlertViewStylePlainTextInput;
    UITextField *tf = [alert textFieldAtIndex:0];
    tf.placeholder = @"uživatelské jméno";
    tf.text = [DLUserProgress sharedProgress].duolingoUsername;
    tf.autocapitalizationType = UITextAutocapitalizationTypeNone;
    tf.autocorrectionType = UITextAutocorrectionTypeNo;
    [alert show];
}

- (void)alertView:(UIAlertView *)alertView clickedButtonAtIndex:(NSInteger)buttonIndex {
    if (buttonIndex == alertView.cancelButtonIndex) {
        self.activeAlertMode = DLAlertModeNone;
        return;
    }

    if (self.activeAlertMode == DLAlertModeLogin) {
        NSString *user = [alertView textFieldAtIndex:0].text;
        NSString *pass = [alertView textFieldAtIndex:1].text;

        [self.spinner startAnimating];
        [[DLDuolingoClient sharedClient] loginWithIdentifier:user password:pass completion:^(BOOL success, NSString *message, NSDictionary *userData) {
            [self.spinner stopAnimating];
            [self setupHeaderView];
            [self.tableView reloadData];
            [self loadLeaderboard];

            UIAlertView *resAlert = [[UIAlertView alloc] initWithTitle:success ? @"Přihlášeno" : @"Chyba přihlášení"
                                                               message:message
                                                              delegate:nil
                                                     cancelButtonTitle:@"OK"
                                                     otherButtonTitles:nil];
            [resAlert show];
        }];
    } else if (self.activeAlertMode == DLAlertModeSyncUsername) {
        NSString *u = [alertView textFieldAtIndex:0].text;
        if (u.length > 0) {
            [self.spinner startAnimating];
            [[DLDuolingoClient sharedClient] fetchProfileForUsername:u completion:^(NSDictionary *profile, NSError *error) {
                [self.spinner stopAnimating];
                [self setupHeaderView];
                [self.tableView reloadData];

                NSString *msg = profile ? [NSString stringWithFormat:@"Načten profil @%@! Streak: %ld, XP: %ld", profile[@"username"], (long)[profile[@"streak"] integerValue], (long)[profile[@"totalXp"] integerValue]] : (error.localizedDescription ?: @"Uživatel nenalezen.");
                UIAlertView *resAlert = [[UIAlertView alloc] initWithTitle:profile ? @"Profil načten" : @"Chyba"
                                                                   message:msg
                                                                  delegate:nil
                                                         cancelButtonTitle:@"OK"
                                                         otherButtonTitles:nil];
                [resAlert show];
            }];
        }
    }
    self.activeAlertMode = DLAlertModeNone;
}

- (void)performSync {
    [self.spinner startAnimating];
    [[DLDuolingoClient sharedClient] syncDuolingoAccountWithCompletion:^(BOOL success, NSString *message) {
        [self.spinner stopAnimating];
        [self setupHeaderView];
        [self.tableView reloadData];
        [self loadLeaderboard];

        UIAlertView *resAlert = [[UIAlertView alloc] initWithTitle:success ? @"Synchronizováno" : @"Chyba"
                                                           message:message
                                                          delegate:nil
                                                 cancelButtonTitle:@"OK"
                                                 otherButtonTitles:nil];
        [resAlert show];
    }];
}

#pragma mark - Table View Data Source

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return 3;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    if (section == 0) return @"Účet & Synchronizace";
    if (section == 1) return [NSString stringWithFormat:@"Žebříček (%@)", self.leagueName ?: @"Live"];
    return @"Zapsané kurzy";
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (section == 0) return 3;
    if (section == 1) return MAX(1, (NSInteger)self.leaderboardEntries.count);
    NSArray *courses = [DLUserProgress sharedProgress].enrolledCourses;
    return MAX(1, (NSInteger)courses.count);
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath {
    return 46.0;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *CellId = @"DLStatCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:CellId];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:CellId];
    }

    DLUserProgress *prog = [DLUserProgress sharedProgress];

    if (indexPath.section == 0) {
        if (indexPath.row == 0) {
            cell.textLabel.text = @"Přihlásit se k účtu";
            cell.detailTextLabel.text = prog.duolingoUsername.length > 0 ? [NSString stringWithFormat:@"@%@", prog.duolingoUsername] : @"Jméno + heslo";
            cell.detailTextLabel.textColor = [UIColor colorWithRed:0.15 green:0.55 blue:0.1 alpha:1.0];
            cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        } else if (indexPath.row == 1) {
            cell.textLabel.text = @"Načíst veřejný profil";
            cell.detailTextLabel.text = @"Podle @jména";
            cell.detailTextLabel.textColor = [UIColor colorWithRed:0.1 green:0.4 blue:0.8 alpha:1.0];
            cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        } else {
            cell.textLabel.text = @"Obnovit ze serveru";
            cell.detailTextLabel.text = @"Synchronizovat";
            cell.detailTextLabel.textColor = [UIColor colorWithRed:0.1 green:0.4 blue:0.8 alpha:1.0];
            cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        }
    } else if (indexPath.section == 1) {
        cell.accessoryType = UITableViewCellAccessoryNone;
        if (self.leaderboardEntries.count == 0) {
            cell.textLabel.text = @"Načítám živý žebříček...";
            cell.detailTextLabel.text = @"";
        } else {
            NSDictionary *entry = self.leaderboardEntries[indexPath.row];
            cell.textLabel.text = [NSString stringWithFormat:@"#%ld  %@", (long)(indexPath.row + 1), entry[@"name"] ?: @"Student"];
            cell.detailTextLabel.text = [NSString stringWithFormat:@"%@ XP", entry[@"score"] ?: @0];
            cell.detailTextLabel.textColor = [UIColor colorWithRed:0.8 green:0.55 blue:0.0 alpha:1.0];
        }
    } else {
        NSArray *courses = prog.enrolledCourses;
        if (courses.count == 0) {
            cell.textLabel.text = [NSString stringWithFormat:@"Aktivní kurz: %@", [prog.activeCourseId uppercaseString]];
            cell.detailTextLabel.text = @"Live";
            cell.accessoryType = UITableViewCellAccessoryNone;
        } else {
            NSDictionary *c = courses[indexPath.row];
            NSString *title = [c[@"title"] length] > 0 ? c[@"title"] : [NSString stringWithFormat:@"%@ -> %@", [c[@"fromLanguage"] uppercaseString], [c[@"learningLanguage"] uppercaseString]];
            cell.textLabel.text = title;
            cell.detailTextLabel.text = [NSString stringWithFormat:@"%@ XP • %@ Korunek", c[@"xp"] ?: @0, c[@"crowns"] ?: @0];
            cell.detailTextLabel.textColor = [UIColor darkGrayColor];
            cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        }
    }

    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.section == 0) {
        if (indexPath.row == 0) [self showLoginPrompt];
        else if (indexPath.row == 1) [self showSyncUsernamePrompt];
        else if (indexPath.row == 2) [self performSync];
    } else if (indexPath.section == 2) {
        NSArray *courses = [DLUserProgress sharedProgress].enrolledCourses;
        if (indexPath.row < (NSInteger)courses.count) {
            NSDictionary *c = courses[indexPath.row];
            NSString *f = c[@"fromLanguage"] ?: @"en";
            NSString *l = c[@"learningLanguage"] ?: @"es";
            [DLUserProgress sharedProgress].activeCourseId = [NSString stringWithFormat:@"%@_%@", f, l];
            [[DLUserProgress sharedProgress] save];
            self.tabBarController.selectedIndex = 0;
        }
    }
}

@end
