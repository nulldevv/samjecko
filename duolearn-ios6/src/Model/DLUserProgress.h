#import <Foundation/Foundation.h>

@interface DLUserProgress : NSObject

@property (nonatomic, assign) NSInteger streak;
@property (nonatomic, assign) NSInteger xp;
@property (nonatomic, assign) NSInteger lingots;
@property (nonatomic, assign) NSInteger hearts;
@property (nonatomic, copy) NSString *activeCourseId; // e.g. "en_es", "cs_en", "en_de"
@property (nonatomic, copy) NSString *activeFromLanguage;
@property (nonatomic, copy) NSString *activeLearningLanguage;
@property (nonatomic, strong) NSMutableSet *completedLessonIds;
@property (nonatomic, strong) NSMutableDictionary *skillCrowns;
@property (nonatomic, assign) BOOL soundEnabled;
@property (nonatomic, copy) NSString *customServerURL;

// Real Duolingo Account & Session properties
@property (nonatomic, copy) NSString *duolingoUserId;
@property (nonatomic, copy) NSString *duolingoUsername;
@property (nonatomic, copy) NSString *duolingoDisplayName;
@property (nonatomic, copy) NSString *duolingoAvatarUrl;
@property (nonatomic, copy) NSString *duolingoJwtToken;
@property (nonatomic, assign) BOOL isDuolingoConnected;
@property (nonatomic, assign) BOOL hasCompletedOnboarding;
@property (nonatomic, strong) NSArray *enrolledCourses;

+ (instancetype)sharedProgress;

- (void)save;
- (void)load;
- (void)resetProgress;

- (BOOL)isLessonCompleted:(NSString *)lessonId;
- (NSInteger)crownsForSkill:(NSString *)skillId;
- (void)completeLesson:(NSString *)lessonId skillId:(NSString *)skillId earnedXP:(NSInteger)xp;

- (BOOL)useHeart;
- (void)refillHearts;

- (void)updateWithDuolingoProfile:(NSDictionary *)profileDict;

@end
