#import "DLUserProgress.h"
#import "DLLocalization.h"

@implementation DLUserProgress

+ (instancetype)sharedProgress {
    static DLUserProgress *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[DLUserProgress alloc] init];
        [instance load];
    });
    return instance;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _streak = 0;
        _xp = 0;
        _lingots = 50;
        _hearts = 5;
        NSString *pref = [[NSLocale preferredLanguages] firstObject] ?: @"en";
        if ([pref hasPrefix:@"cs"] || [pref hasPrefix:@"sk"]) {
            _activeCourseId = @"cs_en";
            _activeFromLanguage = @"cs";
            _activeLearningLanguage = @"en";
        } else {
            _activeCourseId = @"en_es";
            _activeFromLanguage = @"en";
            _activeLearningLanguage = @"es";
        }
        _completedLessonIds = [[NSMutableSet alloc] init];
        _skillCrowns = [[NSMutableDictionary alloc] init];
        _soundEnabled = YES;
        _customServerURL = @"";
        _duolingoUserId = @"";
        _duolingoUsername = @"";
        _duolingoDisplayName = @"";
        _duolingoAvatarUrl = @"";
        _duolingoJwtToken = @"";
        _isDuolingoConnected = NO;
        _hasCompletedOnboarding = NO;
        _enrolledCourses = @[];
    }
    return self;
}

- (void)setActiveCourseId:(NSString *)activeCourseId {
    if (!activeCourseId.length) activeCourseId = @"cs_en";
    if ([activeCourseId rangeOfString:@"_"].location != NSNotFound) {
        NSArray *parts = [activeCourseId componentsSeparatedByString:@"_"];
        if (parts.count >= 2) {
            _activeFromLanguage = [parts[0] copy];
            _activeLearningLanguage = [parts[1] copy];
            _activeCourseId = [activeCourseId copy];
            [[NSNotificationCenter defaultCenter] postNotificationName:kDLLanguageDidChangeNotification object:nil];
            return;
        }
    }
    // Legacy single language code -> from English
    _activeFromLanguage = @"en";
    _activeLearningLanguage = [activeCourseId copy];
    _activeCourseId = [NSString stringWithFormat:@"en_%@", activeCourseId];
    [[NSNotificationCenter defaultCenter] postNotificationName:kDLLanguageDidChangeNotification object:nil];
}

- (void)load {
    NSUserDefaults *defs = [NSUserDefaults standardUserDefaults];
    if ([defs objectForKey:@"DLUserActiveCourse"]) {
        _streak = [defs integerForKey:@"DLUserStreak"];
        _xp = [defs integerForKey:@"DLUserXP"];
        _lingots = [defs integerForKey:@"DLUserLingots"];
        _hearts = [defs integerForKey:@"DLUserHearts"];
        if (_hearts <= 0) _hearts = 5;

        NSString *cId = [defs stringForKey:@"DLUserActiveCourse"] ?: @"cs_en";
        [self setActiveCourseId:cId];

        NSArray *lessons = [defs arrayForKey:@"DLUserCompletedLessons"];
        if (lessons) _completedLessonIds = [NSMutableSet setWithArray:lessons];

        NSDictionary *crowns = [defs dictionaryForKey:@"DLUserSkillCrowns"];
        if (crowns) _skillCrowns = [crowns mutableCopy];

        _soundEnabled = [defs objectForKey:@"DLUserSound"] ? [defs boolForKey:@"DLUserSound"] : YES;
        _customServerURL = [defs stringForKey:@"DLUserServerURL"] ?: @"";

        _duolingoUserId = [defs stringForKey:@"DLDuolingoUserId"] ?: @"";
        _duolingoUsername = [defs stringForKey:@"DLDuolingoUsername"] ?: @"";
        _duolingoDisplayName = [defs stringForKey:@"DLDuolingoDisplayName"] ?: @"";
        _duolingoAvatarUrl = [defs stringForKey:@"DLDuolingoAvatarUrl"] ?: @"";
        _duolingoJwtToken = [defs stringForKey:@"DLDuolingoJwtToken"] ?: @"";
        _isDuolingoConnected = [defs boolForKey:@"DLDuolingoConnected"];
        _hasCompletedOnboarding = [defs boolForKey:@"DLHasCompletedOnboarding"];
        _enrolledCourses = [defs arrayForKey:@"DLDuolingoEnrolledCourses"] ?: @[];
    } else {
        [self save];
    }
}

- (void)save {
    NSUserDefaults *defs = [NSUserDefaults standardUserDefaults];
    [defs setInteger:_streak forKey:@"DLUserStreak"];
    [defs setInteger:_xp forKey:@"DLUserXP"];
    [defs setInteger:_lingots forKey:@"DLUserLingots"];
    [defs setInteger:_hearts forKey:@"DLUserHearts"];
    [defs setObject:_activeCourseId ?: @"cs_en" forKey:@"DLUserActiveCourse"];
    [defs setObject:[_completedLessonIds allObjects] forKey:@"DLUserCompletedLessons"];
    [defs setObject:_skillCrowns forKey:@"DLUserSkillCrowns"];
    [defs setBool:_soundEnabled forKey:@"DLUserSound"];
    [defs setObject:_customServerURL ?: @"" forKey:@"DLUserServerURL"];

    [defs setObject:_duolingoUserId ?: @"" forKey:@"DLDuolingoUserId"];
    [defs setObject:_duolingoUsername ?: @"" forKey:@"DLDuolingoUsername"];
    [defs setObject:_duolingoDisplayName ?: @"" forKey:@"DLDuolingoDisplayName"];
    [defs setObject:_duolingoAvatarUrl ?: @"" forKey:@"DLDuolingoAvatarUrl"];
    [defs setObject:_duolingoJwtToken ?: @"" forKey:@"DLDuolingoJwtToken"];
    [defs setBool:_isDuolingoConnected forKey:@"DLDuolingoConnected"];
    [defs setBool:_hasCompletedOnboarding forKey:@"DLHasCompletedOnboarding"];
    if (_enrolledCourses) [defs setObject:_enrolledCourses forKey:@"DLDuolingoEnrolledCourses"];

    [defs synchronize];
}

- (void)resetProgress {
    _streak = 0;
    _xp = 0;
    _lingots = 50;
    _hearts = 5;
    [_completedLessonIds removeAllObjects];
    [_skillCrowns removeAllObjects];
    _duolingoUserId = @"";
    _duolingoUsername = @"";
    _duolingoDisplayName = @"";
    _duolingoAvatarUrl = @"";
    _duolingoJwtToken = @"";
    _isDuolingoConnected = NO;
    _hasCompletedOnboarding = NO;
    _enrolledCourses = @[];
    [self save];
}

- (BOOL)isLessonCompleted:(NSString *)lessonId {
    if (!lessonId) return NO;
    return [_completedLessonIds containsObject:lessonId];
}

- (NSInteger)crownsForSkill:(NSString *)skillId {
    if (!skillId) return 0;
    NSNumber *num = _skillCrowns[skillId];
    return num ? [num integerValue] : 0;
}

- (void)completeLesson:(NSString *)lessonId skillId:(NSString *)skillId earnedXP:(NSInteger)xpEarned {
    if (lessonId) {
        [_completedLessonIds addObject:lessonId];
    }
    _xp += xpEarned;
    _lingots += 5;

    if (skillId) {
        NSInteger current = [self crownsForSkill:skillId];
        if (current < 6) {
            _skillCrowns[skillId] = @(current + 1);
        }
    }
    [self save];
}

- (BOOL)useHeart {
    if (_hearts > 0) {
        _hearts--;
        [self save];
        return YES;
    }
    return NO;
}

- (void)refillHearts {
    _hearts = 5;
    [self save];
}

- (void)updateWithDuolingoProfile:(NSDictionary *)profileDict {
    if (![profileDict isKindOfClass:[NSDictionary class]]) return;

    if (profileDict[@"id"]) {
        _duolingoUserId = [NSString stringWithFormat:@"%@", profileDict[@"id"]];
    }
    NSString *uname = [profileDict[@"username"] isKindOfClass:[NSString class]] ? profileDict[@"username"] : nil;
    if (uname.length > 0) _duolingoUsername = [uname copy];

    NSString *name = [profileDict[@"name"] isKindOfClass:[NSString class]] ? profileDict[@"name"] : nil;
    if (name.length > 0) {
        _duolingoDisplayName = [name copy];
    } else if (_duolingoUsername.length > 0) {
        _duolingoDisplayName = [_duolingoUsername copy];
    }

    if ([profileDict[@"streak"] respondsToSelector:@selector(integerValue)]) {
        _streak = [profileDict[@"streak"] integerValue];
    }
    if ([profileDict[@"totalXp"] respondsToSelector:@selector(integerValue)]) {
        NSInteger serverXp = [profileDict[@"totalXp"] integerValue];
        if (serverXp > _xp) _xp = serverXp;
    }
    if ([profileDict[@"gems"] respondsToSelector:@selector(integerValue)]) {
        NSInteger g = [profileDict[@"gems"] integerValue];
        if (g > 0) _lingots = g;
    } else if ([profileDict[@"lingots"] respondsToSelector:@selector(integerValue)]) {
        NSInteger l = [profileDict[@"lingots"] integerValue];
        if (l > 0) _lingots = l;
    }
    if ([profileDict[@"picture"] isKindOfClass:[NSString class]]) {
        _duolingoAvatarUrl = [profileDict[@"picture"] copy];
    }

    NSArray *courses = [profileDict[@"courses"] isKindOfClass:[NSArray class]] ? profileDict[@"courses"] : nil;
    if (courses.count > 0) {
        NSMutableArray *cleanCourses = [NSMutableArray array];
        for (NSDictionary *c in courses) {
            if (![c isKindOfClass:[NSDictionary class]]) continue;
            [cleanCourses addObject:@{
                @"id": c[@"id"] ?: @"",
                @"title": c[@"title"] ?: @"",
                @"learningLanguage": c[@"learningLanguage"] ?: @"",
                @"fromLanguage": c[@"fromLanguage"] ?: @"",
                @"xp": c[@"xp"] ?: @0,
                @"crowns": c[@"crowns"] ?: @0
            }];
        }
        _enrolledCourses = cleanCourses;
    }

    NSString *fLang = [profileDict[@"fromLanguage"] isKindOfClass:[NSString class]] ? profileDict[@"fromLanguage"] : nil;
    NSString *lLang = [profileDict[@"learningLanguage"] isKindOfClass:[NSString class]] ? profileDict[@"learningLanguage"] : nil;
    if ((!fLang.length || !lLang.length) && [profileDict[@"currentCourse"] isKindOfClass:[NSDictionary class]]) {
        NSDictionary *cc = profileDict[@"currentCourse"];
        if ([cc[@"fromLanguage"] isKindOfClass:[NSString class]]) fLang = cc[@"fromLanguage"];
        if ([cc[@"learningLanguage"] isKindOfClass:[NSString class]]) lLang = cc[@"learningLanguage"];
    }
    if ((!fLang.length || !lLang.length) && _enrolledCourses.count > 0) {
        NSDictionary *c0 = _enrolledCourses[0];
        if (!fLang.length) fLang = c0[@"fromLanguage"];
        if (!lLang.length) lLang = c0[@"learningLanguage"];
    }
    if (fLang.length > 0 && lLang.length > 0) {
        _activeFromLanguage = [fLang copy];
        _activeLearningLanguage = [lLang copy];
        _activeCourseId = [NSString stringWithFormat:@"%@_%@", fLang, lLang];
    }
    _hasCompletedOnboarding = YES;

    [self save];
    [[NSNotificationCenter defaultCenter] postNotificationName:kDLLanguageDidChangeNotification object:nil];
}

@end
