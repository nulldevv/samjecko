#import "DLDuolingoClient.h"
#import "DLUserProgress.h"
#import "DLCourseData.h"
#import "DLLocalization.h"
#import "NKNet.h"
#import <AVFoundation/AVFoundation.h>
#import <AudioToolbox/AudioToolbox.h>

static NSString * const kDLDuolingoUA = @"Mozilla/5.0 (iPhone; CPU iPhone OS 16_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/16.0 Mobile/15E148 Safari/604.1";

@interface DLDuolingoClient ()
@property (nonatomic, strong) AVAudioPlayer *audioPlayer;
@property (nonatomic, strong) NSMutableDictionary *audioCache;
@property (nonatomic, strong) NSMutableDictionary *courseMemCache;
@end

@implementation DLDuolingoClient

+ (instancetype)sharedClient {
    static DLDuolingoClient *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[DLDuolingoClient alloc] init];
    });
    return instance;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _ttsBaseUrl = @"https://d7mj4aqfscim2.cloudfront.net/";
        _ttsVoices = @{
            @"es": @"es/penelope", @"en": @"en/salli", @"fr": @"fr/mathieu",
            @"de": @"de/marlene", @"cs": @"cs/adina", @"ja": @"ja/mizuki",
            @"it": @"it/carla", @"pt": @"pt/vitoria", @"ru": @"ru/maxim",
            @"pl": @"pl/ewa", @"tr": @"tr/filiz", @"ar": @"ar/zeinainf",
            @"el": @"el/nikos", @"ko": @"ko/seoyeon", @"zh": @"zh/zhiyu",
            @"nl": @"nl/lotte", @"sv": @"sv/astrid", @"no": @"no/liv"
        };
        _audioCache = [NSMutableDictionary dictionary];
        _courseMemCache = [NSMutableDictionary dictionary];
    }
    return self;
}

- (NSDictionary *)authHeaders {
    NSMutableDictionary *h = [NSMutableDictionary dictionaryWithDictionary:@{
        @"User-Agent": kDLDuolingoUA,
        @"Accept": @"application/json"
    }];
    NSString *jwt = [DLUserProgress sharedProgress].duolingoJwtToken;
    if (jwt.length > 0) {
        h[@"Authorization"] = [NSString stringWithFormat:@"Bearer %@", jwt];
    }
    return h;
}

+ (NSString *)extractJwtFromResponse:(NKResponse *)r {
    if (!r) return nil;
    for (NSString *k in r.headers) {
        if ([[k lowercaseString] isEqualToString:@"jwt"]) {
            return r.headers[k];
        }
    }
    for (NSString *cookie in r.setCookies) {
        NSRange rng = [cookie rangeOfString:@"jwt_token="];
        if (rng.location != NSNotFound) {
            NSString *sub = [cookie substringFromIndex:rng.location + rng.length];
            NSArray *parts = [sub componentsSeparatedByString:@";"];
            if (parts.count > 0 && [parts[0] length] > 0) return parts[0];
        }
    }
    return nil;
}

#pragma mark - Version Info & Real Duolingo TTS Audio

- (void)fetchVersionInfoWithCompletion:(void (^)(NSDictionary *info))completion {
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_LOW, 0), ^{
        NKResponse *r = NKGet(@"https://www.duolingo.com/api/1/version_info", @{@"User-Agent": kDLDuolingoUA});
        NSDictionary *info = nil;
        if (r.status == 200 && r.body.length > 0) {
            id json = [NSJSONSerialization JSONObjectWithData:r.body options:0 error:nil];
            if ([json isKindOfClass:[NSDictionary class]]) {
                info = json;
                if ([info[@"supported_directions"] isKindOfClass:[NSDictionary class]]) {
                    [DLLocalization updateSupportedDirections:info[@"supported_directions"]];
                }
                if ([info[@"tts_base_url"] isKindOfClass:[NSString class]]) {
                    self.ttsBaseUrl = info[@"tts_base_url"];
                }
                id voiceInfo = info[@"tts_voice_configuration"];
                if ([voiceInfo isKindOfClass:[NSDictionary class]] && [voiceInfo[@"voices"] isKindOfClass:[NSDictionary class]]) {
                    self.ttsVoices = voiceInfo[@"voices"];
                } else if ([voiceInfo isKindOfClass:[NSString class]]) {
                    NSData *vd = [voiceInfo dataUsingEncoding:NSUTF8StringEncoding];
                    NSDictionary *vp = [NSJSONSerialization JSONObjectWithData:vd options:0 error:nil];
                    if ([vp isKindOfClass:[NSDictionary class]] && [vp[@"voices"] isKindOfClass:[NSDictionary class]]) {
                        self.ttsVoices = vp[@"voices"];
                    }
                }
            }
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            if (completion) completion(info);
        });
    });
}

- (void)playTTSUrl:(NSString *)ttsUrl orWord:(NSString *)word language:(NSString *)lang {
    if (![DLUserProgress sharedProgress].soundEnabled) return;
    NSString *finalUrl = ttsUrl;
    if (!finalUrl.length && word.length > 0) {
        NSString *voice = self.ttsVoices[lang ?: @"es"] ?: @"es/penelope";
        NSString *cleanWord = [[word lowercaseString] stringByTrimmingCharactersInSet:[NSCharacterSet punctuationCharacterSet]];
        NSString *enc = [cleanWord stringByAddingPercentEscapesUsingEncoding:NSUTF8StringEncoding];
        NSString *base = self.ttsBaseUrl ?: @"https://d7mj4aqfscim2.cloudfront.net/";
        if (![base hasSuffix:@"/"]) base = [base stringByAppendingString:@"/"];
        finalUrl = [NSString stringWithFormat:@"%@tts/%@/token/%@", base, voice, enc];
    }
    if (!finalUrl.length) return;

    NSData *cached = nil;
    @synchronized (self.audioCache) {
        cached = self.audioCache[finalUrl];
    }
    if (cached.length > 0) {
        [self playAudioDataOnMain:cached];
        return;
    }

    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        NKResponse *r = NKGet(finalUrl, @{@"User-Agent": kDLDuolingoUA});
        if (r.status == 200 && r.body.length > 200) {
            @synchronized (self.audioCache) {
                if (self.audioCache.count > 60) [self.audioCache removeAllObjects];
                self.audioCache[finalUrl] = r.body;
            }
            dispatch_async(dispatch_get_main_queue(), ^{
                [self playAudioDataOnMain:r.body];
            });
        }
    });
}

- (void)playAudioDataOnMain:(NSData *)data {
    if (!data.length) return;
    [[AVAudioSession sharedInstance] setCategory:AVAudioSessionCategoryPlayback error:nil];
    [[AVAudioSession sharedInstance] setActive:YES error:nil];
    NSError *err = nil;
    self.audioPlayer = [[AVAudioPlayer alloc] initWithData:data error:&err];
    if (self.audioPlayer && !err) {
        [self.audioPlayer prepareToPlay];
        [self.audioPlayer play];
    }
}

#pragma mark - Real Duolingo Login & Profile

- (void)loginWithIdentifier:(NSString *)identifier
                   password:(NSString *)password
                 completion:(void (^)(BOOL success, NSString *message, NSDictionary *userData))completion {
    if (!completion) return;
    NSString *cleanId = [identifier stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (cleanId.length == 0 || password.length == 0) {
        completion(NO, @"Zadej uživatelské jméno/e-mail i heslo.", nil);
        return;
    }

    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        NKResponse *r = NKPostJSON(@"https://www.duolingo.com/2017-06-30/login",
                                   @{@"User-Agent": kDLDuolingoUA, @"Accept": @"application/json"},
                                   @{@"identifier": cleanId, @"password": password});
        BOOL success = NO;
        NSString *msg = nil;
        NSDictionary *userDict = nil;
        NSString *jwtToken = [DLDuolingoClient extractJwtFromResponse:r];

        if (r.status == 200 && r.body.length > 0) {
            id json = [NSJSONSerialization JSONObjectWithData:r.body options:0 error:nil];
            if ([json isKindOfClass:[NSDictionary class]]) {
                userDict = json;
            }
            if (userDict[@"id"] && jwtToken.length > 0) {
                NSString *uid = [NSString stringWithFormat:@"%@", userDict[@"id"]];
                NSString *fields = @"id,username,name,picture,streak,totalXp,gems,lingots,fromLanguage,learningLanguage,courses,currentCourse%7Bid,title,learningLanguage,fromLanguage,xp,crowns,numberOfWords,numberOfSentences,skills,sections,smartTips,pathSectioned%7Bindex,debugName,exampleSentence,units%7BunitIndex,teachingObjective,guidebook%7D%7D%7D";
                NSString *fullUrl = [NSString stringWithFormat:@"https://www.duolingo.com/2017-06-30/users/%@?fields=%@", uid, fields];
                NKResponse *ur = NKGet(fullUrl, @{
                    @"User-Agent": kDLDuolingoUA,
                    @"Accept": @"application/json",
                    @"Authorization": [NSString stringWithFormat:@"Bearer %@", jwtToken]
                });
                if (ur.status == 200 && ur.body.length > 0) {
                    id fullJson = [NSJSONSerialization JSONObjectWithData:ur.body options:0 error:nil];
                    if ([fullJson isKindOfClass:[NSDictionary class]]) {
                        userDict = fullJson;
                        NSString *fL = userDict[@"fromLanguage"] ?: @"en";
                        NSString *lL = userDict[@"learningLanguage"] ?: @"es";
                        [ur.body writeToFile:[self cacheFilePathForFrom:fL learning:lL] atomically:YES];
                    }
                }
            }
            success = YES;
            msg = [NSString stringWithFormat:@"Přihlášen jako %@! Načten reálný postup.", userDict[@"username"] ?: cleanId];
        } else {
            NSString *errDetail = nil;
            if (r.body.length > 0) {
                id json = [NSJSONSerialization JSONObjectWithData:r.body options:0 error:nil];
                if ([json isKindOfClass:[NSDictionary class]]) {
                    errDetail = json[@"details"] ?: json[@"error"];
                }
            }
            if (r.status == 401 || r.status == 400 || r.status == 403) {
                msg = errDetail.length > 0 ? errDetail : @"Neplatné jméno nebo heslo (nebo Duolingo vyžaduje webové ověření). Můžeš také synchronizovat veřejný profil podle jména.";
            } else if (r.error) {
                msg = [NSString stringWithFormat:@"Chyba sítě: %@", r.error.localizedDescription];
            } else {
                msg = [NSString stringWithFormat:@"Duolingo vrátilo stav %ld.", (long)r.status];
            }
        }

        dispatch_async(dispatch_get_main_queue(), ^{
            if (success) {
                DLUserProgress *prog = [DLUserProgress sharedProgress];
                prog.isDuolingoConnected = YES;
                if (jwtToken.length > 0) prog.duolingoJwtToken = jwtToken;
                if (userDict) {
                    [prog updateWithDuolingoProfile:userDict];
                } else {
                    prog.duolingoUsername = cleanId;
                    prog.duolingoDisplayName = cleanId;
                    [prog save];
                }
                [self.courseMemCache removeAllObjects];
                completion(YES, msg, userDict);
            } else {
                completion(NO, msg, nil);
            }
        });
    });
}

- (void)fetchProfileForUsername:(NSString *)username
                     completion:(void (^)(NSDictionary *profile, NSError *error))completion {
    if (!completion) return;
    NSString *cleanUser = [username stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (cleanUser.length == 0) cleanUser = @"duolingo";

    NSString *encoded = [cleanUser stringByAddingPercentEscapesUsingEncoding:NSUTF8StringEncoding];
    NSString *fields = @"id,username,name,picture,streak,totalXp,gems,lingots,fromLanguage,learningLanguage,courses,currentCourse%7Bid,title,learningLanguage,fromLanguage,xp,crowns,numberOfWords,numberOfSentences,skills,sections,smartTips,pathSectioned%7Bindex,debugName,exampleSentence,units%7BunitIndex,teachingObjective,guidebook%7D%7D%7D";
    NSString *urlStr = [NSString stringWithFormat:@"https://www.duolingo.com/2017-06-30/users?username=%@&fields=%@", encoded, fields];

    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        NKResponse *r = NKGet(urlStr, [self authHeaders]);
        NSDictionary *userProfile = nil;
        if (r.status == 200 && r.body.length > 0) {
            id json = [NSJSONSerialization JSONObjectWithData:r.body options:0 error:nil];
            if ([json isKindOfClass:[NSDictionary class]]) {
                NSArray *users = json[@"users"];
                if ([users isKindOfClass:[NSArray class]] && users.count > 0) {
                    userProfile = users[0];
                }
            }
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            if (userProfile) {
                DLUserProgress *prog = [DLUserProgress sharedProgress];
                prog.isDuolingoConnected = YES;
                [prog updateWithDuolingoProfile:userProfile];
                completion(userProfile, nil);
            } else {
                completion(nil, r.error ?: [NSError errorWithDomain:@"DLDuolingoError" code:404 userInfo:@{NSLocalizedDescriptionKey: @"Uživatel nebyl na Duolingu nalezen"}]);
            }
        });
    });
}

- (void)syncDuolingoAccountWithCompletion:(void (^)(BOOL success, NSString *message))completion {
    DLUserProgress *prog = [DLUserProgress sharedProgress];
    if (prog.duolingoUsername.length > 0) {
        [self fetchProfileForUsername:prog.duolingoUsername completion:^(NSDictionary *profile, NSError *error) {
            if (profile) {
                NSString *msg = [NSString stringWithFormat:@"Synchronizováno s @%@! Streak: %ld dní, XP: %ld",
                                 profile[@"username"],
                                 (long)[profile[@"streak"] integerValue],
                                 (long)[profile[@"totalXp"] integerValue]];
                if (completion) completion(YES, msg);
            } else {
                if (completion) completion(NO, error.localizedDescription ?: @"Synchronizace selhala.");
            }
        }];
    } else {
        [self fetchCourseForFromLanguage:prog.activeFromLanguage ?: @"en"
                        learningLanguage:prog.activeLearningLanguage ?: @"es"
                            forceRefresh:YES
                              completion:^(DLCourse *course, NSError *error) {
            if (course) {
                if (completion) completion(YES, [NSString stringWithFormat:@"Načten živý kurz Duolingo: %@ (%lu lekcí)", course.name, (unsigned long)course.skills.count]);
            } else {
                if (completion) completion(NO, error.localizedDescription ?: @"Nelze načíst kurz z Duolinga.");
            }
        }];
    }
}

- (void)logout {
    DLUserProgress *prog = [DLUserProgress sharedProgress];
    prog.duolingoUserId = @"";
    prog.duolingoJwtToken = @"";
    prog.duolingoUsername = @"";
    prog.duolingoDisplayName = @"";
    prog.isDuolingoConnected = NO;
    [prog save];
    [self.courseMemCache removeAllObjects];
}

#pragma mark - Real Duolingo Courses Catalog & Live Curriculum

- (void)fetchAvailableCoursesWithCompletion:(void (^)(NSArray *courses, NSError *error))completion {
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        NKResponse *r = NKGet(@"https://www.duolingo.com/api/1/courses/list", @{@"User-Agent": kDLDuolingoUA});
        NSArray *list = nil;
        if (r.status == 200 && r.body.length > 0) {
            id json = [NSJSONSerialization JSONObjectWithData:r.body options:0 error:nil];
            if ([json isKindOfClass:[NSArray class]]) list = json;
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            if (completion) completion(list, r.error);
        });
    });
}

- (NSString *)cacheFilePathForFrom:(NSString *)fromLang learning:(NSString *)learningLang {
    NSArray *paths = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES);
    NSString *docDir = paths.firstObject ?: NSTemporaryDirectory();
    return [docDir stringByAppendingPathComponent:[NSString stringWithFormat:@"duo_course_%@_%@.json", fromLang ?: @"en", learningLang ?: @"es"]];
}

- (BOOL)ensureGuestAccountForFromLanguage:(NSString *)fromLang learningLanguage:(NSString *)learningLang {
    DLUserProgress *prog = [DLUserProgress sharedProgress];
    if (prog.duolingoJwtToken.length > 0 && prog.duolingoUserId.length > 0) {
        // Switch active course on existing Duolingo session
        NSString *patchUrl = [NSString stringWithFormat:@"https://www.duolingo.com/2017-06-30/users/%@?fields=fromLanguage,learningLanguage", prog.duolingoUserId];
        NSData *patchBody = [NSJSONSerialization dataWithJSONObject:@{
            @"fromLanguage": fromLang ?: @"en",
            @"learningLanguage": learningLang ?: @"es"
        } options:0 error:nil];
        NSMutableDictionary *h = [NSMutableDictionary dictionaryWithDictionary:[self authHeaders]];
        h[@"Content-Type"] = @"application/json";
        NKResponse *pr = NKRequest(@"PATCH", patchUrl, h, patchBody, 15);
        if (pr.status == 200) return YES;
    }

    // Create a fresh real Duolingo account/session for this language pair
    NSString *uuid = [[NSUUID UUID] UUIDString] ?: [NSString stringWithFormat:@"ios6-%ld", (long)time(NULL)];
    NSDictionary *payload = @{
        @"distinctId": uuid,
        @"fromLanguage": fromLang ?: @"en",
        @"learningLanguage": learningLang ?: @"es",
        @"timezone": @"Europe/Prague"
    };
    NKResponse *r = NKPostJSON(@"https://www.duolingo.com/2017-06-30/users?fields=id",
                               @{@"User-Agent": kDLDuolingoUA, @"Accept": @"application/json"},
                               payload);
    if (r.status == 200 && r.body.length > 0) {
        NSString *jwt = [DLDuolingoClient extractJwtFromResponse:r];
        NSDictionary *u = [NSJSONSerialization JSONObjectWithData:r.body options:0 error:nil];
        if ([u isKindOfClass:[NSDictionary class]] && u[@"id"] && jwt.length > 0) {
            prog.duolingoUserId = [NSString stringWithFormat:@"%@", u[@"id"]];
            prog.duolingoJwtToken = jwt;
            [prog save];
            return YES;
        }
    }
    return NO;
}

static NSString *DLSkillEmojiForName(NSString *name, NSInteger iconId) {
    (void)name;
    (void)iconId;
    return @"";
}

- (DLCourse *)parseDuolingoCourseDict:(NSDictionary *)cc fromLang:(NSString *)fromLang learningLang:(NSString *)learningLang {
    if (![cc isKindOfClass:[NSDictionary class]]) return nil;

    NSString *courseKey = [NSString stringWithFormat:@"%@_%@", fromLang ?: @"en", learningLang ?: @"es"];
    NSString *locName = [DLLocalization localizedLanguageNameForCode:learningLang];
    NSString *cName = locName.length > 0 ? locName : ([cc[@"title"] isKindOfClass:[NSString class]] && [cc[@"title"] length] > 0 ? cc[@"title"] : [learningLang uppercaseString]);
    NSString *flag = [learningLang uppercaseString] ?: @"";

    // Extract guidebooks from pathSectioned -> units
    NSMutableArray *guidebooks = [NSMutableArray array];
    NSArray *pathSectioned = [cc[@"pathSectioned"] isKindOfClass:[NSArray class]] ? cc[@"pathSectioned"] : @[];
    for (NSDictionary *sec in pathSectioned) {
        if (![sec isKindOfClass:[NSDictionary class]]) continue;
        NSString *secName = sec[@"debugName"] ?: @"Section";
        NSString *exSent = nil;
        if ([sec[@"exampleSentence"] isKindOfClass:[NSDictionary class]]) {
            exSent = sec[@"exampleSentence"][@"exampleSentence"];
        }
        NSArray *units = [sec[@"units"] isKindOfClass:[NSArray class]] ? sec[@"units"] : @[];
        for (NSDictionary *u in units) {
            if (![u isKindOfClass:[NSDictionary class]]) continue;
            NSString *gbUrl = nil;
            if ([u[@"guidebook"] isKindOfClass:[NSDictionary class]]) {
                gbUrl = u[@"guidebook"][@"url"];
            }
            NSString *obj = [u[@"teachingObjective"] isKindOfClass:[NSString class]] ? u[@"teachingObjective"] : nil;
            if (gbUrl.length > 0) {
                [guidebooks addObject:@{
                    @"unitIndex": u[@"unitIndex"] ?: @(guidebooks.count),
                    @"title": obj ?: [NSString stringWithFormat:@"Unit %lu", (unsigned long)(guidebooks.count + 1)],
                    @"section": secName,
                    @"example": exSent ?: @"",
                    @"url": gbUrl
                }];
            }
        }
    }

    // Also include smartTips if guidebooks are empty
    NSArray *smartTips = [cc[@"smartTips"] isKindOfClass:[NSArray class]] ? cc[@"smartTips"] : @[];
    if (guidebooks.count == 0 && smartTips.count > 0) {
        for (NSUInteger i = 0; i < smartTips.count; i++) {
            NSDictionary *st = smartTips[i];
            if ([st isKindOfClass:[NSDictionary class]] && [st[@"url"] isKindOfClass:[NSString class]]) {
                [guidebooks addObject:@{
                    @"unitIndex": @(i),
                    @"title": [NSString stringWithFormat:@"Grammar Tip %lu", (unsigned long)(i + 1)],
                    @"section": @"Smart Tips",
                    @"example": @"",
                    @"url": st[@"url"]
                }];
            }
        }
    }

    // Build section boundaries from cc[@"sections"]
    NSArray *rawSections = [cc[@"sections"] isKindOfClass:[NSArray class]] ? cc[@"sections"] : @[];
    NSMutableArray *sectionDefs = [NSMutableArray array];
    NSInteger cumulativeRow = 0;
    for (NSUInteger i = 0; i < rawSections.count; i++) {
        NSDictionary *s = rawSections[i];
        if (![s isKindOfClass:[NSDictionary class]]) continue;
        NSInteger numRows = [s[@"numRows"] respondsToSelector:@selector(integerValue)] ? [s[@"numRows"] integerValue] : 15;
        NSString *cefr = [s[@"cefrLevel"] isKindOfClass:[NSString class]] ? s[@"cefrLevel"] : @"";
        NSString *sTitle = [NSString stringWithFormat:@"Sekce %lu%@", (unsigned long)(i + 1), cefr.length > 0 ? [NSString stringWithFormat:@" (%@)", cefr] : @""];
        [sectionDefs addObject:@{
            @"startRow": @(cumulativeRow),
            @"endRow": @(cumulativeRow + numRows),
            @"title": sTitle,
            @"cefr": cefr
        }];
        cumulativeRow += numRows;
    }

    // Flatten skills rows from cc[@"skills"]
    NSArray *skillRows = [cc[@"skills"] isKindOfClass:[NSArray class]] ? cc[@"skills"] : @[];
    NSMutableArray *allSkills = [NSMutableArray array];
    NSMutableArray *groupedSections = [NSMutableArray array];
    NSMutableDictionary *secMap = [NSMutableDictionary dictionary];

    for (NSInteger rIdx = 0; rIdx < (NSInteger)skillRows.count; rIdx++) {
        id rowObj = skillRows[rIdx];
        NSArray *rowArr = [rowObj isKindOfClass:[NSArray class]] ? rowObj : @[rowObj];

        NSString *secTitle = @"Základy (Intro)";
        NSString *cefr = @"Intro";
        for (NSDictionary *sd in sectionDefs) {
            if (rIdx >= [sd[@"startRow"] integerValue] && rIdx < [sd[@"endRow"] integerValue]) {
                secTitle = sd[@"title"];
                cefr = sd[@"cefr"];
                break;
            }
        }

        for (NSDictionary *skDict in rowArr) {
            if (![skDict isKindOfClass:[NSDictionary class]]) continue;
            NSString *skId = skDict[@"id"];
            NSString *skName = skDict[@"name"] ?: skDict[@"shortName"] ?: @"Lesson";
            if (!skId.length) continue;

            NSInteger iconId = [skDict[@"iconId"] respondsToSelector:@selector(integerValue)] ? [skDict[@"iconId"] integerValue] : (NSInteger)allSkills.count;
            DLSkill *sk = [DLSkill skillWithId:skId
                                         title:skName
                                     iconEmoji:DLSkillEmojiForName(skName, iconId)
                                      category:secTitle
                                       lessons:@[]];
            sk.shortName = skDict[@"shortName"] ?: skName;
            sk.urlName = skDict[@"urlName"] ?: skName;
            sk.sectionTitle = secTitle;
            sk.cefrLevel = cefr;
            sk.iconId = iconId;
            sk.totalLevels = [skDict[@"levels"] respondsToSelector:@selector(integerValue)] ? [skDict[@"levels"] integerValue] : 5;
            sk.finishedLevels = [skDict[@"finishedLevels"] respondsToSelector:@selector(integerValue)] ? [skDict[@"finishedLevels"] integerValue] : 0;
            sk.totalLessons = [skDict[@"lessons"] respondsToSelector:@selector(integerValue)] ? [skDict[@"lessons"] integerValue] : 3;
            sk.finishedLessons = [skDict[@"finishedLessons"] respondsToSelector:@selector(integerValue)] ? [skDict[@"finishedLessons"] integerValue] : 0;
            if ([skDict[@"words"] isKindOfClass:[NSArray class]]) sk.words = skDict[@"words"];
            if ([skDict[@"tipsAndNotes"] isKindOfClass:[NSString class]]) sk.tipsAndNotes = skDict[@"tipsAndNotes"];

            if (guidebooks.count > 0) {
                NSDictionary *gb = guidebooks[ MIN((NSUInteger)(allSkills.count / 3), guidebooks.count - 1) ];
                sk.guidebookUrl = gb[@"url"];
            }

            if (sk.finishedLevels > 0) {
                [DLUserProgress sharedProgress].skillCrowns[skId] = @(sk.finishedLevels);
            }

            [allSkills addObject:sk];

            NSMutableArray *secList = secMap[secTitle];
            if (!secList) {
                secList = [NSMutableArray array];
                secMap[secTitle] = secList;
                [groupedSections addObject:@{@"title": secTitle, @"skills": secList}];
            }
            [secList addObject:sk];
        }
    }

    DLCourse *course = [DLCourse courseWithId:courseKey
                                         name:cName
                                    flagEmoji:flag
                               targetLanguage:learningLang
                                       skills:allSkills];
    course.fromLanguage = fromLang;
    course.duolingoCourseId = cc[@"id"] ?: courseKey;
    course.totalWords = [cc[@"numberOfWords"] respondsToSelector:@selector(integerValue)] ? [cc[@"numberOfWords"] integerValue] : 0;
    course.totalSentences = [cc[@"numberOfSentences"] respondsToSelector:@selector(integerValue)] ? [cc[@"numberOfSentences"] integerValue] : 0;
    course.xp = [cc[@"xp"] respondsToSelector:@selector(integerValue)] ? [cc[@"xp"] integerValue] : 0;
    course.crowns = [cc[@"crowns"] respondsToSelector:@selector(integerValue)] ? [cc[@"crowns"] integerValue] : 0;
    course.sections = groupedSections;
    course.guidebooks = guidebooks;
    return course;
}

- (void)fetchCourseForFromLanguage:(NSString *)fromLang
                  learningLanguage:(NSString *)learningLang
                      forceRefresh:(BOOL)forceRefresh
                        completion:(void (^)(DLCourse *course, NSError *error))completion {
    NSString *fLang = fromLang.length > 0 ? fromLang : @"en";
    NSString *lLang = learningLang.length > 0 ? learningLang : @"es";
    NSString *key = [NSString stringWithFormat:@"%@_%@", fLang, lLang];

    if (!forceRefresh) {
        DLCourse *mem = self.courseMemCache[key];
        if (mem && mem.skills.count > 0) {
            if (completion) completion(mem, nil);
            return;
        }
        NSString *cachePath = [self cacheFilePathForFrom:fLang learning:lLang];
        if ([[NSFileManager defaultManager] fileExistsAtPath:cachePath]) {
            NSData *cachedData = [NSData dataWithContentsOfFile:cachePath];
            if (cachedData.length > 0) {
                NSDictionary *uDict = [NSJSONSerialization JSONObjectWithData:cachedData options:0 error:nil];
                if ([uDict isKindOfClass:[NSDictionary class]] && [uDict[@"currentCourse"] isKindOfClass:[NSDictionary class]]) {
                    DLCourse *parsed = [self parseDuolingoCourseDict:uDict[@"currentCourse"] fromLang:fLang learningLang:lLang];
                    if (parsed.skills.count > 0) {
                        self.courseMemCache[key] = parsed;
                        if (completion) completion(parsed, nil);
                        return;
                    }
                }
            }
        }
    }

    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        NSString *apiFrom = [DLLocalization isDirectionNativelySupportedFrom:fLang learning:lLang] ? fLang : @"en";
        if ([apiFrom isEqualToString:lLang]) apiFrom = @"es";
        [self ensureGuestAccountForFromLanguage:apiFrom learningLanguage:lLang];
        DLUserProgress *prog = [DLUserProgress sharedProgress];
        NSString *uid = prog.duolingoUserId;

        DLCourse *course = nil;
        NSError *err = nil;

        if (uid.length > 0) {
            NSString *fields = @"id,username,name,streak,totalXp,gems,lingots,courses,currentCourse%7Bid,title,learningLanguage,fromLanguage,xp,crowns,numberOfWords,numberOfSentences,skills,sections,smartTips,pathSectioned%7Bindex,debugName,exampleSentence,units%7BunitIndex,teachingObjective,guidebook%7D%7D%7D";
            NSString *url = [NSString stringWithFormat:@"https://www.duolingo.com/2017-06-30/users/%@?fields=%@", uid, fields];
            NKResponse *r = NKGet(url, [self authHeaders]);
            if (r.status == 200 && r.body.length > 0) {
                NSDictionary *uDict = [NSJSONSerialization JSONObjectWithData:r.body options:0 error:nil];
                if ([uDict isKindOfClass:[NSDictionary class]] && [uDict[@"currentCourse"] isKindOfClass:[NSDictionary class]]) {
                    [r.body writeToFile:[self cacheFilePathForFrom:fLang learning:lLang] atomically:YES];
                    course = [self parseDuolingoCourseDict:uDict[@"currentCourse"] fromLang:fLang learningLang:lLang];
                    if (course) self.courseMemCache[key] = course;
                }
            } else {
                err = r.error ?: [NSError errorWithDomain:@"DLDuolingoError" code:r.status userInfo:@{NSLocalizedDescriptionKey: [NSString stringWithFormat:@"Duolingo server status %ld", (long)r.status]}];
            }
        } else {
            err = [NSError errorWithDomain:@"DLDuolingoError" code:500 userInfo:@{NSLocalizedDescriptionKey: @"Nepodařilo se vytvořit relaci s Duolingo serverem."}];
        }

        dispatch_async(dispatch_get_main_queue(), ^{
            if (completion) completion(course, err);
        });
    });
}

#pragma mark - Real Duolingo Live Lesson Sessions

- (void)fetchLessonSessionForSkill:(DLSkill *)skill
                      fromLanguage:(NSString *)fromLang
                  learningLanguage:(NSString *)learningLang
                        completion:(void (^)(DLLesson *lesson, NSError *error))completion {
    if (!completion) return;
    NSString *fLang = fromLang.length > 0 ? fromLang : @"en";
    NSString *lLang = learningLang.length > 0 ? learningLang : @"es";
    NSString *apiFrom = [DLLocalization isDirectionNativelySupportedFrom:fLang learning:lLang] ? fLang : @"en";
    if ([apiFrom isEqualToString:lLang]) apiFrom = @"es";

    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        if ([DLUserProgress sharedProgress].duolingoJwtToken.length == 0) {
            [self ensureGuestAccountForFromLanguage:apiFrom learningLanguage:lLang];
        }

        NSArray *challengeTypes = @[
            @"assist", @"characterSelect", @"completeReverseTranslation",
            @"form", @"gapFill", @"judge", @"listen", @"listenTap",
            @"match", @"name", @"partialReverseTranslate", @"select",
            @"tapComplete", @"translate"
        ];

        NSMutableDictionary *payload = [NSMutableDictionary dictionaryWithDictionary:@{
            @"challengeTypes": challengeTypes,
            @"fromLanguage": apiFrom,
            @"learningLanguage": lLang,
            @"isFinalLevel": @NO,
            @"isV2": @YES,
            @"juicy": @YES,
            @"smartTipsVersion": @2,
            @"type": skill.skillId.length > 0 ? @"LESSON" : @"GLOBAL_PRACTICE"
        }];

        if (skill.skillId.length > 0) {
            NSInteger crowns = [[DLUserProgress sharedProgress] crownsForSkill:skill.skillId];
            NSInteger maxLvl = MAX(1, skill.totalLevels);
            payload[@"skillId"] = skill.skillId;
            payload[@"levelIndex"] = @(MIN(crowns, maxLvl - 1));
            payload[@"lessonIndex"] = @(0);
        }

        NSString *url = @"https://www.duolingo.com/2017-06-30/sessions?fields=id,type,learningLanguage,fromLanguage,challenges";
        NKResponse *r = NKPostJSON(url, [self authHeaders], payload);

        // If LESSON failed for any reason (e.g. locked skill), fall back to GLOBAL_PRACTICE on Duolingo
        if (r.status != 200 && [payload[@"type"] isEqualToString:@"LESSON"]) {
            [payload removeObjectForKey:@"skillId"];
            [payload removeObjectForKey:@"levelIndex"];
            [payload removeObjectForKey:@"lessonIndex"];
            payload[@"type"] = @"GLOBAL_PRACTICE";
            r = NKPostJSON(url, [self authHeaders], payload);
        }

        DLLesson *lesson = nil;
        NSError *err = r.error;

        if (r.status == 200 && r.body.length > 0) {
            NSDictionary *sDict = [NSJSONSerialization JSONObjectWithData:r.body options:0 error:nil];
            if ([sDict isKindOfClass:[NSDictionary class]]) {
                NSArray *rawChs = [sDict[@"challenges"] isKindOfClass:[NSArray class]] ? sDict[@"challenges"] : @[];
                NSMutableArray *exercises = [NSMutableArray array];
                for (NSDictionary *ch in rawChs) {
                    DLExercise *ex = [DLExercise exerciseFromDuolingoChallenge:ch fromLanguage:fLang learningLanguage:lLang];
                    if (ex) [exercises addObject:ex];
                }
                if (exercises.count > 0) {
                    NSString *sId = sDict[@"id"] ?: [[NSUUID UUID] UUIDString];
                    lesson = [DLLesson lessonWithId:sId
                                              title:skill.title ?: @"Duolingo Practice"
                                          exercises:exercises];
                    lesson.sessionId = sId;
                    lesson.rawSession = sDict;
                }
            }
        }
        if (!lesson && !err) {
            err = [NSError errorWithDomain:@"DLDuolingoError" code:r.status ?: 500 userInfo:@{NSLocalizedDescriptionKey: @"Nepodařilo se načíst lekci ze serveru Duolingo."}];
        }

        dispatch_async(dispatch_get_main_queue(), ^{
            completion(lesson, err);
        });
    });
}

#pragma mark - Real Duolingo Unit Guidebooks & Vocabulary

- (void)fetchGuidebookAtUrl:(NSString *)guidebookUrl
                 completion:(void (^)(NSArray *phrases, NSArray *words, NSArray *tips, NSError *error))completion {
    if (!completion) return;
    if (!guidebookUrl.length) {
        completion(@[], @[], @[], nil);
        return;
    }

    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        NKResponse *r = NKGet(guidebookUrl, @{@"User-Agent": kDLDuolingoUA});
        NSMutableArray *phrases = [NSMutableArray array];
        NSMutableArray *words = [NSMutableArray array];
        NSMutableArray *tips = [NSMutableArray array];
        NSMutableSet *seenWords = [NSMutableSet set];

        if (r.status == 200 && r.body.length > 0) {
            NSDictionary *gb = [NSJSONSerialization JSONObjectWithData:r.body options:0 error:nil];
            NSArray *elements = [gb isKindOfClass:[NSDictionary class]] && [gb[@"elements"] isKindOfClass:[NSArray class]] ? gb[@"elements"] : @[];
            for (NSDictionary *el in elements) {
                if (![el isKindOfClass:[NSDictionary class]]) continue;
                NSString *type = el[@"type"];
                NSDictionary *inner = [el[@"element"] isKindOfClass:[NSDictionary class]] ? el[@"element"] : nil;
                if (!inner) continue;

                if ([type isEqualToString:@"dialogue"] && [inner[@"phrases"] isKindOfClass:[NSArray class]]) {
                    for (NSDictionary *ph in inner[@"phrases"]) {
                        if (![ph isKindOfClass:[NSDictionary class]]) continue;
                        NSString *front = ph[@"text"][@"styledString"][@"text"];
                        NSString *back = ph[@"subtext"][@"styledString"][@"text"];
                        NSString *tts = ph[@"ttsURL"];
                        if (front.length > 0 && back.length > 0) {
                            [phrases addObject:@{
                                @"front": front,
                                @"back": back,
                                @"tts": tts ?: @""
                            }];
                        }
                        // Also extract individual word hints from blockHints!
                        NSArray *blockHints = ph[@"text"][@"blockHints"];
                        if ([blockHints isKindOfClass:[NSArray class]]) {
                            for (NSDictionary *bh in blockHints) {
                                if (![bh isKindOfClass:[NSDictionary class]]) continue;
                                NSString *val = [bh[@"value"] isKindOfClass:[NSString class]] ? [bh[@"value"] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] : nil;
                                NSString *wTts = [bh[@"tts"] isKindOfClass:[NSString class]] ? bh[@"tts"] : nil;
                                NSArray *rows = bh[@"hintTable"][@"rows"];
                                NSString *hintStr = nil;
                                if ([rows isKindOfClass:[NSArray class]] && rows.count > 0 && [rows[0] isKindOfClass:[NSArray class]]) {
                                    for (NSDictionary *cell in rows[0]) {
                                        if ([cell isKindOfClass:[NSDictionary class]] && [cell[@"hint"] isKindOfClass:[NSString class]]) {
                                            hintStr = cell[@"hint"];
                                            break;
                                        }
                                    }
                                }
                                if (val.length > 1 && hintStr.length > 0 && ![seenWords containsObject:[val lowercaseString]]) {
                                    [seenWords addObject:[val lowercaseString]];
                                    [words addObject:@{
                                        @"front": val,
                                        @"back": hintStr,
                                        @"tts": wTts ?: (tts ?: @"")
                                    }];
                                }
                            }
                        }
                    }
                } else if ([type isEqualToString:@"text"]) {
                    NSString *txt = inner[@"styledString"][@"text"];
                    if (txt.length > 0 && ![txt isEqualToString:@"KEY PHRASES"] && ![txt isEqualToString:@"TIP"]) {
                        [tips addObject:txt];
                    }
                }
            }
        }

        dispatch_async(dispatch_get_main_queue(), ^{
            completion(phrases, words, tips, r.error);
        });
    });
}

#pragma mark - Real Duolingo Leaderboards

- (void)fetchLeaderboardWithCompletion:(void (^)(NSArray *rankings, NSString *leagueName, NSError *error))completion {
    if (!completion) return;
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        DLUserProgress *prog = [DLUserProgress sharedProgress];
        if (prog.duolingoUserId.length == 0) {
            [self ensureGuestAccountForFromLanguage:prog.activeFromLanguage ?: @"en"
                                   learningLanguage:prog.activeLearningLanguage ?: @"es"];
        }
        NSString *uid = prog.duolingoUserId;
        NSMutableArray *rankings = [NSMutableArray array];
        NSString *league = @"Bronze League";

        if (uid.length > 0) {
            NSString *lbUrl = [NSString stringWithFormat:@"https://duolingo-leaderboards-prod.duolingo.com/leaderboards/7d9f5dd1-8423-491a-91f2-2532052038ce/users/%@?client_unlocked=true", uid];
            NKResponse *r = NKGet(lbUrl, [self authHeaders]);
            if (r.status == 200 && r.body.length > 0) {
                NSDictionary *d = [NSJSONSerialization JSONObjectWithData:r.body options:0 error:nil];
                if ([d isKindOfClass:[NSDictionary class]]) {
                    NSArray *tierNames = @[@"Bronze", @"Silver", @"Gold", @"Sapphire", @"Ruby", @"Emerald", @"Amethyst", @"Pearl", @"Obsidian", @"Diamond"];
                    NSInteger tier = [d[@"tier"] respondsToSelector:@selector(integerValue)] ? [d[@"tier"] integerValue] : 0;
                    if (tier >= 0 && tier < (NSInteger)tierNames.count) {
                        league = [NSString stringWithFormat:@"%@ League", tierNames[tier]];
                    }
                    NSDictionary *active = [d[@"active"] isKindOfClass:[NSDictionary class]] ? d[@"active"] : nil;
                    NSDictionary *cohort = [active[@"cohort"] isKindOfClass:[NSDictionary class]] ? active[@"cohort"] : nil;
                    NSArray *rawRanks = [cohort[@"rankings"] isKindOfClass:[NSArray class]] ? cohort[@"rankings"] : @[];
                    for (NSDictionary *rk in rawRanks) {
                        if (![rk isKindOfClass:[NSDictionary class]]) continue;
                        [rankings addObject:@{
                            @"name": rk[@"display_name"] ?: @"Learner",
                            @"score": rk[@"score"] ?: @0,
                            @"streak": rk[@"streak_extended_today"] ?: @NO
                        }];
                    }
                }
            }
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            completion(rankings, league, nil);
        });
    });
}

@end
