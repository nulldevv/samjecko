#import "DLCourseTreeViewController.h"
#import "DLCourseData.h"
#import "DLUserProgress.h"
#import "DLDuolingoClient.h"
#import "DLLocalization.h"
#import "DLLandingViewController.h"
#import "DLLessonViewController.h"
#import "DLIcons.h"
#import <QuartzCore/QuartzCore.h>

@interface DLCourseTreeViewController () <UIAlertViewDelegate>

@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) DLCourse *currentCourse;
@property (nonatomic, strong) UIView *statsHeaderView;
@property (nonatomic, strong) UILabel *streakLabel;
@property (nonatomic, strong) UILabel *lingotsLabel;
@property (nonatomic, strong) UILabel *heartsLabel;
@property (nonatomic, strong) UIButton *courseButton;
@property (nonatomic, strong) DLSkill *selectedSkill;
@property (nonatomic, strong) UIActivityIndicatorView *loadingSpinner;
@property (nonatomic, strong) UILabel *loadingLabel;
@property (nonatomic, copy) NSString *loadedCourseId;
@property (nonatomic, assign) BOOL didCheckOnboarding;

@end

@implementation DLCourseTreeViewController

- (void)viewDidLoad {
    [super viewDidLoad];

    self.title = @"LingoLearn";
    [DLIcons styleAquaNavigationBar:self.navigationController.navigationBar];
    self.view.backgroundColor = [DLIcons aquaPinstripeBackgroundColor];

    self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:DLLocalized(@"nav_language")
                                                                             style:UIBarButtonItemStyleBordered
                                                                            target:self
                                                                            action:@selector(courseButtonTapped)];

    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:DLLocalized(@"nav_practice")
                                                                              style:UIBarButtonItemStyleDone
                                                                             target:self
                                                                             action:@selector(globalPracticeTapped)];

    [self setupStatsHeader];

    self.tableView = [[UITableView alloc] initWithFrame:CGRectMake(0, 48, self.view.bounds.size.width, self.view.bounds.size.height - 48) style:UITableViewStyleGrouped];
    self.tableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.tableView.dataSource = self;
    self.tableView.delegate = self;
    self.tableView.rowHeight = 84.0;
    self.tableView.backgroundColor = [UIColor clearColor];
    self.tableView.backgroundView = nil;
    self.tableView.separatorStyle = UITableViewCellSeparatorStyleSingleLine;
    [self.view addSubview:self.tableView];

    self.loadingSpinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleWhiteLarge];
    self.loadingSpinner.color = [UIColor colorWithRed:0.28 green:0.70 blue:0.08 alpha:1.0];
    self.loadingSpinner.center = CGPointMake(self.view.bounds.size.width / 2.0, 180);
    self.loadingSpinner.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin;
    self.loadingSpinner.hidesWhenStopped = YES;
    [self.view addSubview:self.loadingSpinner];

    self.loadingLabel = [[UILabel alloc] initWithFrame:CGRectMake(20, 210, self.view.bounds.size.width - 40, 40)];
    self.loadingLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    self.loadingLabel.textAlignment = (NSTextAlignment)1;
    self.loadingLabel.font = [UIFont boldSystemFontOfSize:14.0];
    self.loadingLabel.textColor = [UIColor colorWithRed:0.20 green:0.28 blue:0.38 alpha:1.0];
    self.loadingLabel.backgroundColor = [UIColor clearColor];
    self.loadingLabel.numberOfLines = 2;
    self.loadingLabel.hidden = YES;
    [self.view addSubview:self.loadingLabel];

    [[DLDuolingoClient sharedClient] fetchVersionInfoWithCompletion:nil];
    [self reloadCourseDataForceRefresh:NO];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    self.navigationItem.leftBarButtonItem.title = DLLocalized(@"nav_language");
    self.navigationItem.rightBarButtonItem.title = DLLocalized(@"nav_practice");
    NSString *activeId = [DLUserProgress sharedProgress].activeCourseId;
    if (self.loadedCourseId.length > 0 && ![activeId isEqualToString:self.loadedCourseId]) {
        [self reloadCourseDataForceRefresh:NO];
    } else {
        [self updateStatsDisplay];
        [self.tableView reloadData];
    }
}

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    if (!self.didCheckOnboarding) {
        self.didCheckOnboarding = YES;
        if (![DLUserProgress sharedProgress].hasCompletedOnboarding) {
            [self presentLandingScreenModal:NO];
        }
    }
}

- (void)presentLandingScreenModal:(BOOL)isModal {
    DLLandingViewController *landing = [[DLLandingViewController alloc] init];
    landing.isModalPicker = isModal;
    __weak typeof(self) weakSelf = self;
    landing.onCourseSelected = ^(NSString *courseId) {
        [weakSelf reloadCourseDataForceRefresh:NO];
    };
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:landing];
    [DLIcons styleAquaNavigationBar:nav.navigationBar];
    [self presentViewController:nav animated:YES completion:nil];
}

- (void)setupStatsHeader {
    CGFloat w = self.view.bounds.size.width;
    self.statsHeaderView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, w, 48)];
    self.statsHeaderView.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    self.statsHeaderView.backgroundColor = [UIColor colorWithRed:0.98 green:0.98 blue:0.99 alpha:1.0];

    UIView *line = [[UIView alloc] initWithFrame:CGRectMake(0, 47, w, 1)];
    line.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    line.backgroundColor = [UIColor colorWithWhite:0.85 alpha:1.0];
    [self.statsHeaderView addSubview:line];

    self.courseButton = [UIButton buttonWithType:UIButtonTypeCustom];
    self.courseButton.frame = CGRectMake(8, 7, 138, 34);
    self.courseButton.titleLabel.font = [UIFont boldSystemFontOfSize:12.0];
    [self.courseButton setTitleColor:[UIColor colorWithRed:0.20 green:0.55 blue:0.05 alpha:1.0] forState:UIControlStateNormal];
    [self.courseButton addTarget:self action:@selector(courseButtonTapped) forControlEvents:UIControlEventTouchUpInside];
    self.courseButton.layer.cornerRadius = 6.0;
    self.courseButton.layer.borderWidth = 1.0;
    self.courseButton.layer.borderColor = [UIColor colorWithRed:0.65 green:0.82 blue:0.55 alpha:1.0].CGColor;
    self.courseButton.backgroundColor = [UIColor whiteColor];
    self.courseButton.imageEdgeInsets = UIEdgeInsetsMake(0, -4, 0, 4);
    [self.statsHeaderView addSubview:self.courseButton];

    // Streak (Flame icon + label)
    UIImageView *flameIv = [[UIImageView alloc] initWithFrame:CGRectMake(w - 172, 15, 18, 18)];
    flameIv.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
    flameIv.image = [DLIcons flameIcon:CGSizeMake(18, 18)];
    [self.statsHeaderView addSubview:flameIv];

    self.streakLabel = [[UILabel alloc] initWithFrame:CGRectMake(w - 152, 12, 34, 24)];
    self.streakLabel.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
    self.streakLabel.font = [UIFont boldSystemFontOfSize:13.0];
    self.streakLabel.textColor = [UIColor colorWithRed:0.95 green:0.45 blue:0.05 alpha:1.0];
    self.streakLabel.backgroundColor = [UIColor clearColor];
    [self.statsHeaderView addSubview:self.streakLabel];

    // Gems (Diamond icon + label)
    UIImageView *gemIv = [[UIImageView alloc] initWithFrame:CGRectMake(w - 114, 15, 18, 18)];
    gemIv.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
    gemIv.image = [DLIcons gemIcon:CGSizeMake(18, 18)];
    [self.statsHeaderView addSubview:gemIv];

    self.lingotsLabel = [[UILabel alloc] initWithFrame:CGRectMake(w - 94, 12, 38, 24)];
    self.lingotsLabel.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
    self.lingotsLabel.font = [UIFont boldSystemFontOfSize:13.0];
    self.lingotsLabel.textColor = [UIColor colorWithRed:0.15 green:0.45 blue:0.85 alpha:1.0];
    self.lingotsLabel.backgroundColor = [UIColor clearColor];
    [self.statsHeaderView addSubview:self.lingotsLabel];

    // Hearts (Heart icon + label)
    UIImageView *heartIv = [[UIImageView alloc] initWithFrame:CGRectMake(w - 52, 15, 18, 18)];
    heartIv.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
    heartIv.image = [DLIcons heartIcon:CGSizeMake(18, 18)];
    [self.statsHeaderView addSubview:heartIv];

    self.heartsLabel = [[UILabel alloc] initWithFrame:CGRectMake(w - 32, 12, 26, 24)];
    self.heartsLabel.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
    self.heartsLabel.font = [UIFont boldSystemFontOfSize:13.0];
    self.heartsLabel.textColor = [UIColor colorWithRed:0.85 green:0.15 blue:0.2 alpha:1.0];
    self.heartsLabel.backgroundColor = [UIColor clearColor];
    [self.statsHeaderView addSubview:self.heartsLabel];

    [self.view addSubview:self.statsHeaderView];
}

- (void)updateStatsDisplay {
    DLUserProgress *prog = [DLUserProgress sharedProgress];
    self.streakLabel.text = [NSString stringWithFormat:@"%ld", (long)prog.streak];
    self.lingotsLabel.text = [NSString stringWithFormat:@"%ld", (long)prog.lingots];
    self.heartsLabel.text = [NSString stringWithFormat:@"%ld", (long)prog.hearts];
    NSString *name = [DLLocalization localizedLanguageNameForCode:prog.activeLearningLanguage] ?: (self.currentCourse.name ?: [prog.activeLearningLanguage uppercaseString]);
    [self.courseButton setImage:[DLIcons flagIconForCourseId:prog.activeCourseId ?: @"cs_en" size:CGSizeMake(20, 14)] forState:UIControlStateNormal];
    [self.courseButton setTitle:[NSString stringWithFormat:@" %@", name] forState:UIControlStateNormal];
}

- (void)reloadCourseData {
    [self reloadCourseDataForceRefresh:NO];
}

- (void)reloadCourseDataForceRefresh:(BOOL)force {
    DLUserProgress *prog = [DLUserProgress sharedProgress];
    self.loadedCourseId = prog.activeCourseId;
    [self updateStatsDisplay];

    [self.loadingSpinner startAnimating];
    self.loadingLabel.text = DLLocalized(@"loading_curriculum");
    self.loadingLabel.hidden = NO;

    [[DLDuolingoClient sharedClient] fetchCourseForFromLanguage:prog.activeFromLanguage ?: @"en"
                                               learningLanguage:prog.activeLearningLanguage ?: @"es"
                                                   forceRefresh:force
                                                     completion:^(DLCourse *course, NSError *error) {
        [self.loadingSpinner stopAnimating];
        self.loadingLabel.hidden = YES;

        if (course && course.skills.count > 0) {
            self.currentCourse = course;
            self.title = [NSString stringWithFormat:@"%@ (%lu)", course.name, (unsigned long)course.skills.count];
            [self updateStatsDisplay];
            [self.tableView reloadData];
        } else {
            self.currentCourse = [DLCourseData courseWithId:prog.activeLearningLanguage ?: @"es"];
            [self updateStatsDisplay];
            [self.tableView reloadData];
            if (error) {
                UIAlertView *av = [[UIAlertView alloc] initWithTitle:@"LingoLearn"
                                                             message:error.localizedDescription
                                                            delegate:nil
                                                   cancelButtonTitle:@"OK"
                                                   otherButtonTitles:nil];
                [av show];
            }
        }
    }];
}

- (void)courseButtonTapped {
    [self presentLandingScreenModal:YES];
}

- (void)globalPracticeTapped {
    [self fetchAndLaunchSessionForSkill:nil];
}

- (void)actionSheet:(UIActionSheet *)actionSheet clickedButtonAtIndex:(NSInteger)buttonIndex {
    if (buttonIndex == actionSheet.cancelButtonIndex) return;

    if (actionSheet.tag == 999) {
        if (buttonIndex == 0) {
            [self fetchAndLaunchSessionForSkill:self.selectedSkill];
        } else if (buttonIndex == 1) {
            [[DLUserProgress sharedProgress] refillHearts];
            [self updateStatsDisplay];
        }
        return;
    }
}

#pragma mark - Table View Data Source & Delegate

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    if (self.currentCourse.sections.count > 0) {
        return self.currentCourse.sections.count;
    }
    return 1;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    if (self.currentCourse.sections.count > 0) {
        NSDictionary *sec = self.currentCourse.sections[section];
        NSArray *sks = sec[@"skills"];
        return [NSString stringWithFormat:@"%@ — %lu témat", sec[@"title"], (unsigned long)sks.count];
    }
    if (!self.currentCourse) return @"Načítám ze serveru...";
    return [NSString stringWithFormat:@"%@ — Osnova (%lu lekcí)", self.currentCourse.name, (unsigned long)self.currentCourse.skills.count];
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (self.currentCourse.sections.count > 0) {
        NSDictionary *sec = self.currentCourse.sections[section];
        NSArray *sks = sec[@"skills"];
        return sks.count;
    }
    return self.currentCourse.skills.count;
}

- (DLSkill *)skillAtIndexPath:(NSIndexPath *)indexPath {
    if (self.currentCourse.sections.count > 0) {
        NSDictionary *sec = self.currentCourse.sections[indexPath.section];
        NSArray *sks = sec[@"skills"];
        if (indexPath.row < (NSInteger)sks.count) return sks[indexPath.row];
    }
    if (indexPath.row < (NSInteger)self.currentCourse.skills.count) {
        return self.currentCourse.skills[indexPath.row];
    }
    return nil;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *CellId = @"DLSkillCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:CellId];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:CellId];
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;

        UIView *iconBg = [[UIView alloc] initWithFrame:CGRectMake(12, 14, 54, 54)];
        iconBg.tag = 101;
        iconBg.layer.cornerRadius = 27.0;
        iconBg.layer.borderWidth = 3.0;
        iconBg.clipsToBounds = YES;
        [cell.contentView addSubview:iconBg];

        UIImageView *iconIv = [[UIImageView alloc] initWithFrame:CGRectMake(12, 12, 30, 30)];
        iconIv.tag = 102;
        iconIv.contentMode = UIViewContentModeScaleAspectFit;
        [iconBg addSubview:iconIv];

        UILabel *titleLabel = [[UILabel alloc] initWithFrame:CGRectMake(76, 14, 185, 22)];
        titleLabel.tag = 103;
        titleLabel.font = [UIFont boldSystemFontOfSize:16.0];
        titleLabel.textColor = [UIColor colorWithRed:0.2 green:0.2 blue:0.2 alpha:1.0];
        titleLabel.backgroundColor = [UIColor clearColor];
        [cell.contentView addSubview:titleLabel];

        UIView *crownBadge = [[UIView alloc] initWithFrame:CGRectMake(76, 40, 96, 20)];
        crownBadge.tag = 104;
        crownBadge.backgroundColor = [UIColor colorWithRed:1.0 green:0.95 blue:0.8 alpha:1.0];
        crownBadge.layer.cornerRadius = 4.0;
        [cell.contentView addSubview:crownBadge];

        UIImageView *crownIv = [[UIImageView alloc] initWithFrame:CGRectMake(5, 3, 14, 14)];
        crownIv.image = [DLIcons crownIcon:CGSizeMake(14, 14)];
        [crownBadge addSubview:crownIv];

        UILabel *crownLbl = [[UILabel alloc] initWithFrame:CGRectMake(22, 0, 70, 20)];
        crownLbl.tag = 106;
        crownLbl.font = [UIFont boldSystemFontOfSize:11.0];
        crownLbl.textColor = [UIColor colorWithRed:0.75 green:0.50 blue:0.0 alpha:1.0];
        crownLbl.backgroundColor = [UIColor clearColor];
        [crownBadge addSubview:crownLbl];

        UILabel *lessonCountLabel = [[UILabel alloc] initWithFrame:CGRectMake(178, 40, 102, 20)];
        lessonCountLabel.tag = 105;
        lessonCountLabel.font = [UIFont systemFontOfSize:12.0];
        lessonCountLabel.textColor = [UIColor grayColor];
        lessonCountLabel.backgroundColor = [UIColor clearColor];
        [cell.contentView addSubview:lessonCountLabel];
    }

    DLSkill *skill = [self skillAtIndexPath:indexPath];
    NSInteger crowns = [[DLUserProgress sharedProgress] crownsForSkill:skill.skillId];
    NSInteger maxLvl = skill.totalLevels > 0 ? skill.totalLevels : 5;
    NSInteger numLessons = skill.totalLessons > 0 ? skill.totalLessons : (skill.lessons.count > 0 ? skill.lessons.count : 3);

    UIView *iconBg = [cell.contentView viewWithTag:101];
    UIImageView *iconIv = (UIImageView *)[iconBg viewWithTag:102];
    UILabel *titleLabel = (UILabel *)[cell.contentView viewWithTag:103];
    UIView *crownBadge = [cell.contentView viewWithTag:104];
    UILabel *crownLbl = (UILabel *)[crownBadge viewWithTag:106];
    UILabel *lessonCountLabel = (UILabel *)[cell.contentView viewWithTag:105];

    iconIv.image = [DLIcons skillIconForTitle:skill.title index:(indexPath.section * 17 + indexPath.row)];
    titleLabel.text = skill.title;
    crownLbl.text = [NSString stringWithFormat:DLLocalized(@"level_format"), (long)crowns, (long)maxLvl];
    lessonCountLabel.text = [NSString stringWithFormat:DLLocalized(@"lessons_live_format"), (long)numLessons];

    if (crowns > 0) {
        iconBg.backgroundColor = [UIColor colorWithRed:0.88 green:0.98 blue:0.82 alpha:1.0];
        iconBg.layer.borderColor = [UIColor colorWithRed:0.35 green:0.75 blue:0.1 alpha:1.0].CGColor;
    } else {
        iconBg.backgroundColor = [UIColor colorWithRed:0.90 green:0.95 blue:1.0 alpha:1.0];
        iconBg.layer.borderColor = [UIColor colorWithRed:0.25 green:0.60 blue:0.95 alpha:1.0].CGColor;
    }

    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    self.selectedSkill = [self skillAtIndexPath:indexPath];
    if (!self.selectedSkill) return;

    if ([DLUserProgress sharedProgress].hearts <= 0) {
        UIActionSheet *sheet = [[UIActionSheet alloc] initWithTitle:@"0 Hearts!"
                                                           delegate:self
                                                  cancelButtonTitle:DLLocalized(@"cancel")
                                             destructiveButtonTitle:nil
                                                  otherButtonTitles:DLLocalized(@"continue_btn"), @"Refill Hearts (5)", nil];
        sheet.tag = 999;
        [sheet showFromTabBar:self.tabBarController.tabBar];
        return;
    }

    [self fetchAndLaunchSessionForSkill:self.selectedSkill];
}

- (void)fetchAndLaunchSessionForSkill:(DLSkill *)skill {
    DLUserProgress *prog = [DLUserProgress sharedProgress];
    [self.loadingSpinner startAnimating];
    self.loadingLabel.text = DLLocalized(@"loading_lesson");
    self.loadingLabel.hidden = NO;
    self.view.userInteractionEnabled = NO;

    [[DLDuolingoClient sharedClient] fetchLessonSessionForSkill:skill
                                                   fromLanguage:prog.activeFromLanguage ?: @"en"
                                               learningLanguage:prog.activeLearningLanguage ?: @"es"
                                                     completion:^(DLLesson *lesson, NSError *error) {
        [self.loadingSpinner stopAnimating];
        self.loadingLabel.hidden = YES;
        self.view.userInteractionEnabled = YES;

        if (lesson && lesson.exercises.count > 0) {
            DLLessonViewController *lessonVC = [[DLLessonViewController alloc] initWithSkill:skill lesson:lesson];
            UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:lessonVC];
            [DLIcons styleAquaNavigationBar:nav.navigationBar];
            [self presentViewController:nav animated:YES completion:nil];
        } else {
            UIAlertView *av = [[UIAlertView alloc] initWithTitle:@"LingoLearn"
                                                         message:error.localizedDescription ?: @"No exercises returned."
                                                        delegate:nil
                                               cancelButtonTitle:@"OK"
                                               otherButtonTitles:nil];
            [av show];
        }
    }];
}

@end
