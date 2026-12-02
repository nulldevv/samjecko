#import <Foundation/Foundation.h>
#import "DLCourse.h"

@interface DLDuolingoClient : NSObject

@property (nonatomic, copy) NSString *ttsBaseUrl;
@property (nonatomic, strong) NSDictionary *ttsVoices;

+ (instancetype)sharedClient;

// Account & Profile
- (void)loginWithIdentifier:(NSString *)identifier
                   password:(NSString *)password
                 completion:(void (^)(BOOL success, NSString *message, NSDictionary *userData))completion;

- (void)fetchProfileForUsername:(NSString *)username
                     completion:(void (^)(NSDictionary *profile, NSError *error))completion;

- (void)syncDuolingoAccountWithCompletion:(void (^)(BOOL success, NSString *message))completion;

- (void)logout;

// Real Duolingo Curriculum, Sessions, Guidebooks, TTS & Leaderboards
- (void)fetchVersionInfoWithCompletion:(void (^)(NSDictionary *info))completion;

- (void)fetchAvailableCoursesWithCompletion:(void (^)(NSArray *courses, NSError *error))completion;

- (void)fetchCourseForFromLanguage:(NSString *)fromLang
                  learningLanguage:(NSString *)learningLang
                      forceRefresh:(BOOL)forceRefresh
                        completion:(void (^)(DLCourse *course, NSError *error))completion;

- (void)fetchLessonSessionForSkill:(DLSkill *)skill
                      fromLanguage:(NSString *)fromLang
                  learningLanguage:(NSString *)learningLang
                        completion:(void (^)(DLLesson *lesson, NSError *error))completion;

- (void)fetchGuidebookAtUrl:(NSString *)guidebookUrl
                 completion:(void (^)(NSArray *phrases, NSArray *words, NSArray *tips, NSError *error))completion;

- (void)fetchLeaderboardWithCompletion:(void (^)(NSArray *rankings, NSString *leagueName, NSError *error))completion;

- (void)playTTSUrl:(NSString *)ttsUrl orWord:(NSString *)word language:(NSString *)lang;

// Synchronous helper for self-test
- (DLCourse *)parseDuolingoCourseDict:(NSDictionary *)cc fromLang:(NSString *)fromLang learningLang:(NSString *)learningLang;

@end
