#import "DLAppDelegate.h"
#import "NKNet.h"
#import "DLDuolingoClient.h"
#import "DLUserProgress.h"
#import "DLLocalization.h"
#import "DLCourseTreeViewController.h"
#import "DLFlashcardsViewController.h"
#import "DLProfileViewController.h"
#import "DLSettingsViewController.h"
#import "DLIcons.h"

@implementation DLAppDelegate

- (void)updateTabBarTitles {
    NSArray *vcs = self.tabBarController.viewControllers;
    if (vcs.count >= 4) {
        ((UIViewController *)vcs[0]).tabBarItem.title = DLLocalized(@"tab_courses");
        ((UIViewController *)vcs[1]).tabBarItem.title = DLLocalized(@"tab_words");
        ((UIViewController *)vcs[2]).tabBarItem.title = DLLocalized(@"tab_profile");
        ((UIViewController *)vcs[3]).tabBarItem.title = DLLocalized(@"tab_settings");
    }
}

- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
    NKSelfTestIfRequested(@"DuoLearn", ^(void (^log)(NSString *)) {
        dispatch_semaphore_t sem = dispatch_semaphore_create(0);
        [[DLDuolingoClient sharedClient] fetchCourseForFromLanguage:@"cs"
                                                   learningLanguage:@"en"
                                                       forceRefresh:YES
                                                         completion:^(DLCourse *course, NSError *error) {
            log([NSString stringWithFormat:@"CS->EN Course: %@ skills=%lu sections=%lu guidebooks=%lu err=%@",
                 course.name, (unsigned long)course.skills.count, (unsigned long)course.sections.count,
                 (unsigned long)course.guidebooks.count, error.localizedDescription]);
            if (course.skills.count > 0) {
                DLSkill *sk0 = course.skills[0];
                log([NSString stringWithFormat:@"First skill: %@ (%@)", sk0.title, sk0.skillId]);
                [[DLDuolingoClient sharedClient] fetchLessonSessionForSkill:sk0
                                                               fromLanguage:@"cs"
                                                           learningLanguage:@"en"
                                                                 completion:^(DLLesson *lesson, NSError *lErr) {
                    log([NSString stringWithFormat:@"Lesson session: %@ exercises=%lu err=%@",
                         lesson.sessionId, (unsigned long)lesson.exercises.count, lErr.localizedDescription]);
                    if (lesson.exercises.count > 0) {
                        DLExercise *ex0 = lesson.exercises[0];
                        log([NSString stringWithFormat:@"Ex0 [%@]: %@ | Q: %@ -> A: %@ | tts=%@",
                             ex0.challengeType, ex0.prompt, ex0.question, ex0.correctAnswer, ex0.ttsUrl]);
                    }
                    dispatch_semaphore_signal(sem);
                }];
            } else {
                dispatch_semaphore_signal(sem);
            }
        }];
        dispatch_semaphore_wait(sem, dispatch_time(DISPATCH_TIME_NOW, (int64_t)(25 * NSEC_PER_SEC)));
    });

    self.window = [[UIWindow alloc] initWithFrame:[[UIScreen mainScreen] bounds]];

    // 1. Learn (Tree)
    DLCourseTreeViewController *treeVC = [[DLCourseTreeViewController alloc] init];
    UINavigationController *navTree = [[UINavigationController alloc] initWithRootViewController:treeVC];
    navTree.tabBarItem = [[UITabBarItem alloc] initWithTitle:DLLocalized(@"tab_courses") image:[DLIcons coursesTabIcon] tag:0];

    // 2. Flashcards & Guidebooks
    DLFlashcardsViewController *flashVC = [[DLFlashcardsViewController alloc] init];
    UINavigationController *navFlash = [[UINavigationController alloc] initWithRootViewController:flashVC];
    navFlash.tabBarItem = [[UITabBarItem alloc] initWithTitle:DLLocalized(@"tab_words") image:[DLIcons wordsTabIcon] tag:1];

    // 3. Profile & Leaderboard
    DLProfileViewController *profileVC = [[DLProfileViewController alloc] init];
    UINavigationController *navProfile = [[UINavigationController alloc] initWithRootViewController:profileVC];
    navProfile.tabBarItem = [[UITabBarItem alloc] initWithTitle:DLLocalized(@"tab_profile") image:[DLIcons profileTabIcon] tag:2];

    // 4. Settings
    DLSettingsViewController *settingsVC = [[DLSettingsViewController alloc] init];
    UINavigationController *navSettings = [[UINavigationController alloc] initWithRootViewController:settingsVC];
    navSettings.tabBarItem = [[UITabBarItem alloc] initWithTitle:DLLocalized(@"tab_settings") image:[DLIcons settingsTabIcon] tag:3];

    NSArray *navs = @[navTree, navFlash, navProfile, navSettings];
    for (UINavigationController *nav in navs) {
        [DLIcons styleAquaNavigationBar:nav.navigationBar];
    }

    self.tabBarController = [[UITabBarController alloc] init];
    self.tabBarController.viewControllers = navs;

    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(updateTabBarTitles)
                                                 name:kDLLanguageDidChangeNotification
                                               object:nil];

    self.window.rootViewController = self.tabBarController;
    [self.window makeKeyAndVisible];
    return YES;
}

@end
