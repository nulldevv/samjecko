#import "DLLandingViewController.h"
#import "DLUserProgress.h"
#import "DLDuolingoClient.h"
#import "DLLocalization.h"
#import "DLIcons.h"
#import <QuartzCore/QuartzCore.h>

typedef NS_ENUM(NSInteger, DLLandingStep) {
    DLLandingStepSelectFromLanguage = 0,
    DLLandingStepSelectLearningLanguage = 1
};

typedef NS_ENUM(NSInteger, DLLandingAlertMode) {
    DLLandingAlertNone = 0,
    DLLandingAlertLogin = 1,
    DLLandingAlertSyncUsername = 2
};

@interface DLLandingViewController ()

@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) UISegmentedControl *stepSegment;
@property (nonatomic, strong) UIButton *loginBtn;
@property (nonatomic, strong) UILabel *subtitleLabel;
@property (nonatomic, strong) UIActivityIndicatorView *spinner;

@property (nonatomic, assign) DLLandingStep currentStep;
@property (nonatomic, assign) DLLandingAlertMode alertMode;
@property (nonatomic, copy) NSString *selectedFromLang;
@property (nonatomic, strong) NSArray *fromLanguages;
@property (nonatomic, strong) NSArray *nativeTargetLanguages;
@property (nonatomic, strong) NSArray *otherTargetLanguages;

@end

@implementation DLLandingViewController

- (void)viewDidLoad {
    [super viewDidLoad];

    DLUserProgress *prog = [DLUserProgress sharedProgress];
    self.selectedFromLang = prog.activeFromLanguage.length > 0 ? prog.activeFromLanguage : [DLLocalization currentUILanguageCode];
    self.currentStep = DLLandingStepSelectLearningLanguage;

    [DLIcons styleAquaNavigationBar:self.navigationController.navigationBar];
    self.view.backgroundColor = [DLIcons aquaPinstripeBackgroundColor];
    self.title = @"LingoLearn";

    if (self.isModalPicker || prog.hasCompletedOnboarding) {
        self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:DLLocalized(@"cancel")
                                                                                 style:UIBarButtonItemStyleBordered
                                                                                target:self
                                                                                action:@selector(closeTapped)];
    }

    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:DLLocalized(@"sign_in")
                                                                              style:UIBarButtonItemStyleDone
                                                                             target:self
                                                                             action:@selector(loginButtonTapped)];

    self.tableView = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStyleGrouped];
    self.tableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.tableView.backgroundColor = [UIColor clearColor];
    self.tableView.backgroundView = nil;
    self.tableView.dataSource = self;
    self.tableView.delegate = self;
    self.tableView.rowHeight = 52.0;
    [self.view addSubview:self.tableView];

    self.spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleWhiteLarge];
    self.spinner.color = [UIColor colorWithRed:0.28 green:0.70 blue:0.08 alpha:1.0];
    self.spinner.center = CGPointMake(self.view.bounds.size.width / 2.0, 190);
    self.spinner.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin;
    self.spinner.hidesWhenStopped = YES;
    [self.view addSubview:self.spinner];

    [self rebuildLanguageLists];
    [self setupHeaderView];

    [[DLDuolingoClient sharedClient] fetchVersionInfoWithCompletion:^(NSDictionary *info) {
        [self rebuildLanguageLists];
        [self.tableView reloadData];
    }];
}

- (void)rebuildLanguageLists {
    self.fromLanguages = [DLLocalization allFromLanguages];
    NSArray *allTargets = [DLLocalization allLearningLanguagesForFromLanguage:self.selectedFromLang];
    NSMutableArray *nat = [NSMutableArray array];
    NSMutableArray *oth = [NSMutableArray array];
    for (NSDictionary *item in allTargets) {
        if ([item[@"isNativeDirection"] boolValue]) {
            [nat addObject:item];
        } else {
            [oth addObject:item];
        }
    }
    self.nativeTargetLanguages = nat;
    self.otherTargetLanguages = oth;
}

- (void)setupHeaderView {
    CGFloat w = self.view.bounds.size.width;
    UIView *header = [[UIView alloc] initWithFrame:CGRectMake(0, 0, w, 192)];
    header.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    header.backgroundColor = [UIColor clearColor];

    // Glossy Hero Card
    UIView *card = [[UIView alloc] initWithFrame:CGRectMake(10, 10, w - 20, 174)];
    card.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    card.backgroundColor = [UIColor colorWithRed:0.96 green:0.99 blue:0.94 alpha:1.0];
    card.layer.cornerRadius = 10.0;
    card.layer.borderWidth = 1.0;
    card.layer.borderColor = [UIColor colorWithRed:0.55 green:0.78 blue:0.45 alpha:1.0].CGColor;
    card.layer.shadowColor = [UIColor blackColor].CGColor;
    card.layer.shadowOffset = CGSizeMake(0, 2);
    card.layer.shadowOpacity = 0.16;
    card.layer.shadowRadius = 3.0;
    [header addSubview:card];

    UIImageView *mascot = [[UIImageView alloc] initWithImage:[DLIcons mascotIcon:CGSizeMake(48, 48)]];
    mascot.frame = CGRectMake(14, 12, 48, 48);
    [card addSubview:mascot];

    UILabel *titleLbl = [[UILabel alloc] initWithFrame:CGRectMake(70, 12, w - 100, 24)];
    titleLbl.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    titleLbl.text = @"LingoLearn • Duolingo Live";
    titleLbl.font = [UIFont boldSystemFontOfSize:17.0];
    titleLbl.textColor = [UIColor colorWithRed:0.18 green:0.50 blue:0.05 alpha:1.0];
    titleLbl.backgroundColor = [UIColor clearColor];
    [card addSubview:titleLbl];

    self.subtitleLabel = [[UILabel alloc] initWithFrame:CGRectMake(70, 36, w - 100, 32)];
    self.subtitleLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    self.subtitleLabel.text = DLLocalized(@"landing_subtitle");
    self.subtitleLabel.font = [UIFont systemFontOfSize:12.0];
    self.subtitleLabel.textColor = [UIColor colorWithRed:0.28 green:0.42 blue:0.24 alpha:1.0];
    self.subtitleLabel.numberOfLines = 2;
    self.subtitleLabel.backgroundColor = [UIColor clearColor];
    [card addSubview:self.subtitleLabel];

    self.loginBtn = [UIButton buttonWithType:UIButtonTypeCustom];
    self.loginBtn.frame = CGRectMake(14, 74, w - 48, 40);
    self.loginBtn.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    [self.loginBtn setTitle:DLLocalized(@"landing_have_account") forState:UIControlStateNormal];
    [self.loginBtn setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    self.loginBtn.titleLabel.font = [UIFont boldSystemFontOfSize:14.0];
    [DLIcons styleAquaButton:self.loginBtn baseColor:[UIColor colorWithRed:0.28 green:0.70 blue:0.08 alpha:1.0]];
    [self.loginBtn addTarget:self action:@selector(loginButtonTapped) forControlEvents:UIControlEventTouchUpInside];
    [card addSubview:self.loginBtn];

    NSString *speakTitle = [NSString stringWithFormat:@"1. Mluvím: %@", [DLLocalization nativeLanguageNameForCode:self.selectedFromLang]];
    NSString *learnTitle = @"2. Chci se učit (42 jazyků)";
    if (![[DLLocalization currentUILanguageCode] isEqualToString:@"cs"]) {
        speakTitle = [NSString stringWithFormat:@"1. I speak: %@", [DLLocalization nativeLanguageNameForCode:self.selectedFromLang]];
        learnTitle = @"2. I want to learn (42)";
    }

    self.stepSegment = [[UISegmentedControl alloc] initWithItems:@[speakTitle, learnTitle]];
    self.stepSegment.frame = CGRectMake(14, 124, w - 48, 36);
    self.stepSegment.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    self.stepSegment.segmentedControlStyle = UISegmentedControlStyleBar;
    self.stepSegment.tintColor = [UIColor colorWithRed:0.28 green:0.70 blue:0.08 alpha:1.0];
    self.stepSegment.selectedSegmentIndex = self.currentStep;
    [self.stepSegment addTarget:self action:@selector(stepSegmentChanged:) forControlEvents:UIControlEventValueChanged];
    [card addSubview:self.stepSegment];

    self.tableView.tableHeaderView = header;
}

- (void)stepSegmentChanged:(UISegmentedControl *)seg {
    self.currentStep = (DLLandingStep)seg.selectedSegmentIndex;
    [self.tableView reloadData];
}

- (void)closeTapped {
    [self dismissViewControllerAnimated:YES completion:nil];
}

#pragma mark - Login & Real Progress Sync

- (void)loginButtonTapped {
    UIActionSheet *sheet = [[UIActionSheet alloc] initWithTitle:DLLocalized(@"login_title")
                                                       delegate:self
                                              cancelButtonTitle:DLLocalized(@"cancel")
                                         destructiveButtonTitle:nil
                                              otherButtonTitles:@"Přihlásit se (jméno/e-mail + heslo)", @"Načíst reálný postup podle @jména", nil];
    [sheet showInView:self.view];
}

- (void)actionSheet:(UIActionSheet *)actionSheet clickedButtonAtIndex:(NSInteger)buttonIndex {
    if (buttonIndex == actionSheet.cancelButtonIndex) return;
    if (buttonIndex == 0) {
        self.alertMode = DLLandingAlertLogin;
        UIAlertView *av = [[UIAlertView alloc] initWithTitle:DLLocalized(@"login_title")
                                                     message:DLLocalized(@"login_prompt")
                                                    delegate:self
                                           cancelButtonTitle:DLLocalized(@"cancel")
                                           otherButtonTitles:DLLocalized(@"sign_in"), nil];
        av.alertViewStyle = UIAlertViewStyleLoginAndPasswordInput;
        UITextField *uField = [av textFieldAtIndex:0];
        uField.placeholder = @"username / email";
        uField.text = [DLUserProgress sharedProgress].duolingoUsername;
        uField.autocapitalizationType = UITextAutocapitalizationTypeNone;
        uField.autocorrectionType = UITextAutocorrectionTypeNo;
        UITextField *pField = [av textFieldAtIndex:1];
        pField.placeholder = @"password";
        [av show];
    } else if (buttonIndex == 1) {
        self.alertMode = DLLandingAlertSyncUsername;
        UIAlertView *av = [[UIAlertView alloc] initWithTitle:DLLocalized(@"sync_public_title")
                                                     message:@"Zadej své Duolingo @jméno pro automatické načtení tvých kurzů, XP, streaku a postupu:"
                                                    delegate:self
                                           cancelButtonTitle:DLLocalized(@"cancel")
                                           otherButtonTitles:@"Načíst postup", nil];
        av.alertViewStyle = UIAlertViewStylePlainTextInput;
        UITextField *uField = [av textFieldAtIndex:0];
        uField.placeholder = @"username";
        uField.text = [DLUserProgress sharedProgress].duolingoUsername;
        uField.autocapitalizationType = UITextAutocapitalizationTypeNone;
        uField.autocorrectionType = UITextAutocorrectionTypeNo;
        [av show];
    }
}

- (void)alertView:(UIAlertView *)alertView clickedButtonAtIndex:(NSInteger)buttonIndex {
    if (buttonIndex == alertView.cancelButtonIndex) {
        self.alertMode = DLLandingAlertNone;
        return;
    }

    if (self.alertMode == DLLandingAlertLogin) {
        NSString *u = [alertView textFieldAtIndex:0].text;
        NSString *p = [alertView textFieldAtIndex:1].text;
        [self.spinner startAnimating];
        self.view.userInteractionEnabled = NO;
        [[DLDuolingoClient sharedClient] loginWithIdentifier:u password:p completion:^(BOOL success, NSString *message, NSDictionary *userData) {
            [self.spinner stopAnimating];
            self.view.userInteractionEnabled = YES;
            if (success) {
                DLUserProgress *prog = [DLUserProgress sharedProgress];
                prog.hasCompletedOnboarding = YES;
                [prog save];
                if (self.onCourseSelected) {
                    self.onCourseSelected(prog.activeCourseId);
                }
                [self dismissViewControllerAnimated:YES completion:nil];
            } else {
                UIAlertView *errAv = [[UIAlertView alloc] initWithTitle:@"Přihlášení"
                                                                message:message
                                                               delegate:nil
                                                      cancelButtonTitle:@"OK"
                                                      otherButtonTitles:nil];
                [errAv show];
            }
        }];
    } else if (self.alertMode == DLLandingAlertSyncUsername) {
        NSString *u = [alertView textFieldAtIndex:0].text;
        [self.spinner startAnimating];
        self.view.userInteractionEnabled = NO;
        [[DLDuolingoClient sharedClient] fetchProfileForUsername:u completion:^(NSDictionary *profile, NSError *error) {
            [self.spinner stopAnimating];
            self.view.userInteractionEnabled = YES;
            if (profile) {
                DLUserProgress *prog = [DLUserProgress sharedProgress];
                prog.hasCompletedOnboarding = YES;
                [prog save];
                if (self.onCourseSelected) {
                    self.onCourseSelected(prog.activeCourseId);
                }
                [self dismissViewControllerAnimated:YES completion:nil];
            } else {
                UIAlertView *errAv = [[UIAlertView alloc] initWithTitle:@"Chyba"
                                                                message:error.localizedDescription ?: @"Uživatel nenalezen."
                                                               delegate:nil
                                                      cancelButtonTitle:@"OK"
                                                      otherButtonTitles:nil];
                [errAv show];
            }
        }];
    }
    self.alertMode = DLLandingAlertNone;
}

#pragma mark - Table View Data Source & Delegate

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    if (self.currentStep == DLLandingStepSelectFromLanguage) {
        return 1;
    }
    NSArray *enrolled = [DLUserProgress sharedProgress].enrolledCourses;
    return (enrolled.count > 0) ? 3 : 2;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    if (self.currentStep == DLLandingStepSelectFromLanguage) {
        return DLLocalized(@"landing_i_speak");
    }
    NSArray *enrolled = [DLUserProgress sharedProgress].enrolledCourses;
    NSInteger offset = (enrolled.count > 0) ? 1 : 0;
    if (enrolled.count > 0 && section == 0) {
        return @"Tvoje zapsané kurzy z účtu Duolingo";
    }
    if (section == offset) {
        return [NSString stringWithFormat:@"%@ (%@)", DLLocalized(@"landing_native_courses"), [DLLocalization nativeLanguageNameForCode:self.selectedFromLang]];
    }
    return DLLocalized(@"landing_all_duolingo_courses");
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (self.currentStep == DLLandingStepSelectFromLanguage) {
        return self.fromLanguages.count;
    }
    NSArray *enrolled = [DLUserProgress sharedProgress].enrolledCourses;
    NSInteger offset = (enrolled.count > 0) ? 1 : 0;
    if (enrolled.count > 0 && section == 0) {
        return enrolled.count;
    }
    if (section == offset) {
        return self.nativeTargetLanguages.count;
    }
    return self.otherTargetLanguages.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *CellId = @"DLLandingLangCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:CellId];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:CellId];
        cell.textLabel.font = [UIFont boldSystemFontOfSize:16.0];
        cell.detailTextLabel.font = [UIFont systemFontOfSize:12.0];
        cell.detailTextLabel.textColor = [UIColor colorWithRed:0.35 green:0.42 blue:0.50 alpha:1.0];
    }

    if (self.currentStep == DLLandingStepSelectFromLanguage) {
        NSDictionary *lang = self.fromLanguages[indexPath.row];
        NSString *code = lang[@"code"];
        cell.imageView.image = [DLIcons flagIconForCourseId:code size:CGSizeMake(30, 20)];
        cell.textLabel.text = lang[@"nativeName"];
        cell.detailTextLabel.text = [NSString stringWithFormat:@"%@ (%@)", [DLLocalization localizedLanguageNameForCode:code], [code uppercaseString]];
        cell.accessoryType = [code isEqualToString:self.selectedFromLang] ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryDisclosureIndicator;
        return cell;
    }

    NSArray *enrolled = [DLUserProgress sharedProgress].enrolledCourses;
    NSInteger offset = (enrolled.count > 0) ? 1 : 0;
    if (enrolled.count > 0 && indexPath.section == 0) {
        NSDictionary *c = enrolled[indexPath.row];
        NSString *f = c[@"fromLanguage"] ?: @"en";
        NSString *l = c[@"learningLanguage"] ?: @"es";
        NSString *cId = [NSString stringWithFormat:@"%@_%@", f, l];
        cell.imageView.image = [DLIcons flagIconForCourseId:cId size:CGSizeMake(30, 20)];
        cell.textLabel.text = [c[@"title"] length] > 0 ? c[@"title"] : [DLLocalization localizedLanguageNameForCode:l];
        cell.detailTextLabel.text = [NSString stringWithFormat:@"%@ XP • %@ korunek (%@ -> %@)", c[@"xp"] ?: @0, c[@"crowns"] ?: @0, [f uppercaseString], [l uppercaseString]];
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        return cell;
    }

    NSArray *list = (indexPath.section == offset) ? self.nativeTargetLanguages : self.otherTargetLanguages;
    NSDictionary *item = list[indexPath.row];
    NSString *code = item[@"code"];
    NSString *cId = item[@"courseId"];
    cell.imageView.image = [DLIcons flagIconForCourseId:cId size:CGSizeMake(30, 20)];
    cell.textLabel.text = item[@"localizedName"];
    BOOL isNative = [item[@"isNativeDirection"] boolValue];
    cell.detailTextLabel.text = isNative
        ? [NSString stringWithFormat:@"%@ • Kurz z jazyka %@", item[@"nativeName"], [DLLocalization nativeLanguageNameForCode:self.selectedFromLang]]
        : [NSString stringWithFormat:@"%@ • Osnova Duolingo (%@)", item[@"nativeName"], [code uppercaseString]];
    cell.accessoryType = [cId isEqualToString:[DLUserProgress sharedProgress].activeCourseId] ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryDisclosureIndicator;
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];

    if (self.currentStep == DLLandingStepSelectFromLanguage) {
        NSDictionary *lang = self.fromLanguages[indexPath.row];
        self.selectedFromLang = lang[@"code"];
        [DLUserProgress sharedProgress].activeFromLanguage = self.selectedFromLang;
        [self rebuildLanguageLists];
        self.currentStep = DLLandingStepSelectLearningLanguage;
        [self setupHeaderView];
        [self.tableView reloadData];
        return;
    }

    NSArray *enrolled = [DLUserProgress sharedProgress].enrolledCourses;
    NSInteger offset = (enrolled.count > 0) ? 1 : 0;
    NSString *chosenCourseId = nil;

    if (enrolled.count > 0 && indexPath.section == 0) {
        NSDictionary *c = enrolled[indexPath.row];
        NSString *f = c[@"fromLanguage"] ?: self.selectedFromLang;
        NSString *l = c[@"learningLanguage"] ?: @"es";
        chosenCourseId = [NSString stringWithFormat:@"%@_%@", f, l];
    } else {
        NSArray *list = (indexPath.section == offset) ? self.nativeTargetLanguages : self.otherTargetLanguages;
        NSDictionary *item = list[indexPath.row];
        chosenCourseId = item[@"courseId"];
    }

    if (chosenCourseId.length > 0) {
        DLUserProgress *prog = [DLUserProgress sharedProgress];
        prog.activeCourseId = chosenCourseId;
        prog.hasCompletedOnboarding = YES;
        [prog save];
        if (self.onCourseSelected) {
            self.onCourseSelected(chosenCourseId);
        }
        [self dismissViewControllerAnimated:YES completion:nil];
    }
}

@end
