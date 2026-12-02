#import "DLCourse.h"

static NSString *DLNormAnswer(NSString *s) {
    if (!s) return @"";
    NSString *lower = [s lowercaseString];
    NSMutableCharacterSet *punct = [NSMutableCharacterSet punctuationCharacterSet];
    [punct addCharactersInString:@"¡¿.,!?;:\"'()[]{}"];
    NSArray *parts = [lower componentsSeparatedByCharactersInSet:punct];
    NSString *joined = [parts componentsJoinedByString:@" "];
    NSArray *words = [joined componentsSeparatedByCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    NSMutableArray *clean = [NSMutableArray array];
    for (NSString *w in words) {
        if (w.length > 0) [clean addObject:w];
    }
    return [clean componentsJoinedByString:@" "];
}

@implementation DLExercise

+ (instancetype)exerciseWithPrompt:(NSString *)prompt
                          question:(NSString *)question
                           options:(NSArray *)options
                     correctAnswer:(NSString *)correctAnswer {
    DLExercise *ex = [[DLExercise alloc] init];
    ex.type = DLExerciseTypeMultipleChoice;
    ex.prompt = prompt;
    ex.question = question;
    ex.options = options;
    ex.correctAnswer = correctAnswer;
    ex.correctSolutions = correctAnswer ? @[correctAnswer] : @[];
    return ex;
}

+ (instancetype)wordOrderExerciseWithPrompt:(NSString *)prompt
                                   question:(NSString *)question
                                  wordTiles:(NSArray *)wordTiles
                              correctAnswer:(NSString *)correctAnswer {
    DLExercise *ex = [[DLExercise alloc] init];
    ex.type = DLExerciseTypeWordOrder;
    ex.prompt = prompt;
    ex.question = question;
    ex.wordTiles = wordTiles;
    ex.correctAnswer = correctAnswer;
    ex.correctSolutions = correctAnswer ? @[correctAnswer] : @[];
    return ex;
}

+ (instancetype)exerciseFromDuolingoChallenge:(NSDictionary *)ch
                                 fromLanguage:(NSString *)fromLang
                             learningLanguage:(NSString *)learningLang {
    if (![ch isKindOfClass:[NSDictionary class]]) return nil;
    NSString *ctype = ch[@"type"] ?: @"translate";
    NSString *prompt = ch[@"prompt"];
    NSString *tts = [ch[@"tts"] isKindOfClass:[NSString class]] ? ch[@"tts"] : nil;
    if (!tts && [ch[@"slowTts"] isKindOfClass:[NSString class]]) tts = ch[@"slowTts"];
    NSMutableDictionary *tileTts = [NSMutableDictionary dictionary];

    // 1. Multiple Choice types: select, assist, characterSelect, judge, gapFill, form, readComprehension
    NSArray *rawChoices = [ch[@"choices"] isKindOfClass:[NSArray class]] ? ch[@"choices"] : nil;
    NSNumber *correctIdxNum = [ch[@"correctIndex"] isKindOfClass:[NSNumber class]] ? ch[@"correctIndex"] : nil;

    if (correctIdxNum != nil && rawChoices.count > 0) {
        NSMutableArray *opts = [NSMutableArray array];
        for (id item in rawChoices) {
            if ([item isKindOfClass:[NSString class]]) {
                [opts addObject:item];
            } else if ([item isKindOfClass:[NSDictionary class]]) {
                NSString *txt = item[@"phrase"] ?: item[@"text"] ?: item[@"character"] ?: @"";
                if (txt.length > 0) {
                    [opts addObject:txt];
                    if ([item[@"tts"] isKindOfClass:[NSString class]]) {
                        tileTts[txt] = item[@"tts"];
                    }
                }
            }
        }
        NSInteger cIdx = [correctIdxNum integerValue];
        if (cIdx >= 0 && cIdx < (NSInteger)opts.count) {
            NSString *correct = opts[cIdx];
            NSString *header = @"Vyber správný překlad";
            if ([ctype isEqualToString:@"select"]) header = @"Vyber správné slovo";
            else if ([ctype isEqualToString:@"assist"]) header = @"Jak se řekne:";
            else if ([ctype isEqualToString:@"gapFill"] || [ctype isEqualToString:@"form"]) header = @"Doplň chybějící slovo";
            else if ([ctype isEqualToString:@"judge"]) header = @"Vyber správnou větu";

            DLExercise *ex = [DLExercise exerciseWithPrompt:header
                                                   question:prompt ?: @"Vyber správnou odpověď"
                                                    options:opts
                                              correctAnswer:correct];
            ex.challengeType = ctype;
            ex.ttsUrl = tts ?: tileTts[correct];
            ex.tileTtsMap = tileTts;
            ex.rawChallenge = ch;
            return ex;
        }
    }

    // 2. Pair matching challenges (match / characterMatch / listenMatch)
    NSArray *pairs = [ch[@"pairs"] isKindOfClass:[NSArray class]] ? ch[@"pairs"] : nil;
    if (pairs.count >= 2) {
        NSDictionary *p0 = pairs[0];
        if ([p0 isKindOfClass:[NSDictionary class]]) {
            NSString *qWord = p0[@"fromToken"] ?: p0[@"character"] ?: p0[@"learningWord"] ?: @"";
            NSString *aWord = p0[@"learningToken"] ?: p0[@"transliteration"] ?: p0[@"fromWord"] ?: @"";
            if (qWord.length > 0 && aWord.length > 0) {
                NSMutableArray *opts = [NSMutableArray array];
                for (NSDictionary *p in pairs) {
                    if (![p isKindOfClass:[NSDictionary class]]) continue;
                    NSString *cand = p[@"learningToken"] ?: p[@"transliteration"] ?: p[@"fromWord"];
                    if (cand.length > 0 && ![opts containsObject:cand] && opts.count < 4) {
                        [opts addObject:cand];
                        if ([p[@"tts"] isKindOfClass:[NSString class]]) tileTts[cand] = p[@"tts"];
                    }
                }
                if (opts.count >= 2) {
                    DLExercise *ex = [DLExercise exerciseWithPrompt:@"Přiřaď správný pár"
                                                           question:qWord
                                                            options:opts
                                                      correctAnswer:aWord];
                    ex.challengeType = ctype;
                    ex.ttsUrl = tts ?: tileTts[aWord];
                    ex.tileTtsMap = tileTts;
                    ex.rawChallenge = ch;
                    return ex;
                }
            }
        }
    }

    // 3. Word Bank / Translation / ListenTap challenges
    NSMutableArray *tiles = [NSMutableArray array];
    if (rawChoices.count > 0) {
        for (id item in rawChoices) {
            if ([item isKindOfClass:[NSString class]]) {
                [tiles addObject:item];
            } else if ([item isKindOfClass:[NSDictionary class]]) {
                NSString *txt = item[@"text"] ?: item[@"phrase"] ?: @"";
                if (txt.length > 0) {
                    [tiles addObject:txt];
                    if ([item[@"tts"] isKindOfClass:[NSString class]]) {
                        tileTts[txt] = item[@"tts"];
                    }
                }
            }
        }
    }

    NSArray *solutions = [ch[@"correctSolutions"] isKindOfClass:[NSArray class]] ? ch[@"correctSolutions"] : nil;
    NSString *bestSol = solutions.count > 0 ? solutions[0] : nil;
    if (!bestSol && [ch[@"solutionTranslation"] isKindOfClass:[NSString class]]) {
        bestSol = ch[@"solutionTranslation"];
    }
    if (!bestSol && [ch[@"correctTokens"] isKindOfClass:[NSArray class]]) {
        bestSol = [ch[@"correctTokens"] componentsJoinedByString:@" "];
    }
    if (!bestSol && [ctype isEqualToString:@"listenTap"] && prompt.length > 0) {
        bestSol = prompt;
    }

    if (bestSol.length > 0) {
        if (tiles.count == 0) {
            NSArray *parts = [bestSol componentsSeparatedByCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
            for (NSString *w in parts) {
                if (w.length > 0) [tiles addObject:w];
            }
        }
        NSString *header = @"Přelož tuto větu";
        NSString *qText = prompt ?: bestSol;
        if ([ctype isEqualToString:@"listenTap"] || [ctype isEqualToString:@"listen"]) {
            header = @"Poslechni si větu a poskládej ji";
            if ([ch[@"solutionTranslation"] isKindOfClass:[NSString class]]) {
                qText = [NSString stringWithFormat:@"(%@)", ch[@"solutionTranslation"]];
            } else {
                qText = @"Klepni na reproduktor a poskládej slyšenou větu";
            }
            bestSol = prompt ?: bestSol;
        } else if ([ctype isEqualToString:@"completeReverseTranslation"] || [ctype isEqualToString:@"tapComplete"]) {
            header = @"Doplň překlad věty";
        }

        DLExercise *ex = [DLExercise wordOrderExerciseWithPrompt:header
                                                        question:qText
                                                       wordTiles:tiles
                                                   correctAnswer:bestSol];
        ex.challengeType = ctype;
        if (solutions.count > 0) {
            NSMutableArray *allSols = [NSMutableArray arrayWithArray:solutions];
            if (![allSols containsObject:bestSol]) [allSols addObject:bestSol];
            ex.correctSolutions = allSols;
        } else {
            ex.correctSolutions = @[bestSol];
        }
        if ([ch[@"solutionTranslation"] isKindOfClass:[NSString class]]) {
            ex.hint = ch[@"solutionTranslation"];
        }
        ex.ttsUrl = tts;
        ex.tileTtsMap = tileTts;
        ex.rawChallenge = ch;
        return ex;
    }

    return nil;
}

- (BOOL)isAnswerCorrect:(NSString *)userAnswer {
    NSString *normUser = DLNormAnswer(userAnswer);
    if (normUser.length == 0) return NO;
    if ([normUser isEqualToString:DLNormAnswer(self.correctAnswer)]) return YES;
    for (NSString *sol in self.correctSolutions) {
        if ([normUser isEqualToString:DLNormAnswer(sol)]) return YES;
    }
    return NO;
}

@end

@implementation DLLesson

+ (instancetype)lessonWithId:(NSString *)lessonId title:(NSString *)title exercises:(NSArray *)exercises {
    DLLesson *l = [[DLLesson alloc] init];
    l.lessonId = lessonId;
    l.title = title;
    l.exercises = exercises;
    return l;
}

@end

@implementation DLSkill

+ (instancetype)skillWithId:(NSString *)skillId
                      title:(NSString *)title
                  iconEmoji:(NSString *)emoji
                   category:(NSString *)category
                    lessons:(NSArray *)lessons {
    DLSkill *s = [[DLSkill alloc] init];
    s.skillId = skillId;
    s.title = title;
    s.iconEmoji = emoji;
    s.category = category;
    s.lessons = lessons;
    return s;
}

@end

@implementation DLCourse

+ (instancetype)courseWithId:(NSString *)courseId
                        name:(NSString *)name
                   flagEmoji:(NSString *)flag
              targetLanguage:(NSString *)targetLanguage
                      skills:(NSArray *)skills {
    DLCourse *c = [[DLCourse alloc] init];
    c.courseId = courseId;
    c.name = name;
    c.flagEmoji = flag;
    c.targetLanguage = targetLanguage;
    c.skills = skills;
    return c;
}

@end
