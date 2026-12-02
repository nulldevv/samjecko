#import <Foundation/Foundation.h>

typedef NS_ENUM(NSInteger, DLExerciseType) {
    DLExerciseTypeMultipleChoice = 0,
    DLExerciseTypeWordOrder = 1,
    DLExerciseTypeTranslate = 2
};

@interface DLExercise : NSObject

@property (nonatomic, assign) DLExerciseType type;
@property (nonatomic, copy) NSString *challengeType;
@property (nonatomic, copy) NSString *prompt;
@property (nonatomic, copy) NSString *question;
@property (nonatomic, strong) NSArray *options;
@property (nonatomic, copy) NSString *correctAnswer;
@property (nonatomic, strong) NSArray *correctSolutions;
@property (nonatomic, strong) NSArray *wordTiles;
@property (nonatomic, copy) NSString *hint;
@property (nonatomic, copy) NSString *ttsUrl;
@property (nonatomic, strong) NSDictionary *tileTtsMap;
@property (nonatomic, strong) NSDictionary *rawChallenge;

+ (instancetype)exerciseWithPrompt:(NSString *)prompt
                          question:(NSString *)question
                           options:(NSArray *)options
                     correctAnswer:(NSString *)correctAnswer;

+ (instancetype)wordOrderExerciseWithPrompt:(NSString *)prompt
                                   question:(NSString *)question
                                  wordTiles:(NSArray *)wordTiles
                              correctAnswer:(NSString *)correctAnswer;

+ (instancetype)exerciseFromDuolingoChallenge:(NSDictionary *)ch
                                 fromLanguage:(NSString *)fromLang
                             learningLanguage:(NSString *)learningLang;

- (BOOL)isAnswerCorrect:(NSString *)userAnswer;

@end

@interface DLLesson : NSObject

@property (nonatomic, copy) NSString *lessonId;
@property (nonatomic, copy) NSString *sessionId;
@property (nonatomic, copy) NSString *title;
@property (nonatomic, strong) NSArray *exercises;
@property (nonatomic, strong) NSDictionary *rawSession;

+ (instancetype)lessonWithId:(NSString *)lessonId title:(NSString *)title exercises:(NSArray *)exercises;

@end

@interface DLSkill : NSObject

@property (nonatomic, copy) NSString *skillId;
@property (nonatomic, copy) NSString *urlName;
@property (nonatomic, copy) NSString *title;
@property (nonatomic, copy) NSString *shortName;
@property (nonatomic, copy) NSString *iconEmoji;
@property (nonatomic, copy) NSString *category;
@property (nonatomic, copy) NSString *sectionTitle;
@property (nonatomic, copy) NSString *cefrLevel;
@property (nonatomic, assign) NSInteger iconId;
@property (nonatomic, assign) NSInteger totalLevels;
@property (nonatomic, assign) NSInteger finishedLevels;
@property (nonatomic, assign) NSInteger totalLessons;
@property (nonatomic, assign) NSInteger finishedLessons;
@property (nonatomic, strong) NSArray *words;
@property (nonatomic, copy) NSString *tipsAndNotes;
@property (nonatomic, copy) NSString *guidebookUrl;
@property (nonatomic, strong) NSArray *lessons;

+ (instancetype)skillWithId:(NSString *)skillId
                      title:(NSString *)title
                  iconEmoji:(NSString *)emoji
                   category:(NSString *)category
                    lessons:(NSArray *)lessons;

@end

@interface DLCourse : NSObject

@property (nonatomic, copy) NSString *courseId;
@property (nonatomic, copy) NSString *duolingoCourseId;
@property (nonatomic, copy) NSString *name;
@property (nonatomic, copy) NSString *flagEmoji;
@property (nonatomic, copy) NSString *fromLanguage;
@property (nonatomic, copy) NSString *targetLanguage;
@property (nonatomic, assign) NSInteger totalWords;
@property (nonatomic, assign) NSInteger totalSentences;
@property (nonatomic, assign) NSInteger xp;
@property (nonatomic, assign) NSInteger crowns;
@property (nonatomic, strong) NSArray *skills;
@property (nonatomic, strong) NSArray *sections;
@property (nonatomic, strong) NSArray *guidebooks;

+ (instancetype)courseWithId:(NSString *)courseId
                        name:(NSString *)name
                   flagEmoji:(NSString *)flag
              targetLanguage:(NSString *)targetLanguage
                      skills:(NSArray *)skills;

@end
