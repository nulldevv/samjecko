#import "DLCourseData.h"

@implementation DLCourseData

+ (NSArray *)allCourses {
    static NSArray *courses = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        courses = @[
            [self buildSpanishCourse],
            [self buildFrenchCourse],
            [self buildGermanCourse],
            [self buildCzechCourse],
            [self buildJapaneseCourse]
        ];
    });
    return courses;
}

+ (DLCourse *)courseWithId:(NSString *)courseId {
    for (DLCourse *c in [self allCourses]) {
        if ([c.courseId isEqualToString:courseId]) {
            return c;
        }
    }
    return [[self allCourses] firstObject];
}

+ (DLCourse *)buildSpanishCourse {
    // 1. Basics 1
    DLExercise *e1 = [DLExercise exerciseWithPrompt:@"Select the correct translation"
                                           question:@"Hello"
                                            options:@[@"Hola", @"Adiós", @"Por favor", @"Gracias"]
                                      correctAnswer:@"Hola"];
    
    DLExercise *e2 = [DLExercise wordOrderExerciseWithPrompt:@"Tap words in correct order"
                                                    question:@"Hello, good morning!"
                                                   wordTiles:@[@"Hola,", @"buenos", @"días!", @"noches", @"adiós"]
                                               correctAnswer:@"Hola, buenos días!"];
    
    DLExercise *e3 = [DLExercise exerciseWithPrompt:@"Select the correct translation"
                                           question:@"Thank you very much"
                                            options:@[@"Muchas gracias", @"De nada", @"Perdón", @"Buenos días"]
                                      correctAnswer:@"Muchas gracias"];

    DLLesson *l1 = [DLLesson lessonWithId:@"es_b1_l1" title:@"Greetings" exercises:@[e1, e2, e3]];

    DLExercise *e4 = [DLExercise exerciseWithPrompt:@"Select the correct translation"
                                           question:@"Yes, please"
                                            options:@[@"Sí, por favor", @"No, gracias", @"Hola amigo", @"Buenas tardes"]
                                      correctAnswer:@"Sí, por favor"];
    DLExercise *e5 = [DLExercise wordOrderExerciseWithPrompt:@"Tap words in correct order"
                                                    question:@"Goodbye, see you later"
                                                   wordTiles:@[@"Adiós,", @"hasta", @"luego", @"hola", @"nunca"]
                                               correctAnswer:@"Adiós, hasta luego"];
    DLLesson *l2 = [DLLesson lessonWithId:@"es_b1_l2" title:@"Politeness" exercises:@[e4, e5]];

    DLSkill *s1 = [DLSkill skillWithId:@"es_b1" title:@"Basics 1" iconEmoji:@"" category:@"Unit 1" lessons:@[l1, l2]];

    // 2. Food & Drink
    DLExercise *ef1 = [DLExercise exerciseWithPrompt:@"What is 'the bread' in Spanish?"
                                            question:@"Bread"
                                             options:@[@"El pan", @"El agua", @"La leche", @"La manzana"]
                                       correctAnswer:@"El pan"];
    DLExercise *ef2 = [DLExercise wordOrderExerciseWithPrompt:@"Tap words in correct order"
                                                     question:@"I drink water"
                                                    wordTiles:@[@"Yo", @"bebo", @"agua", @"leche", @"como"]
                                                correctAnswer:@"Yo bebo agua"];
    DLExercise *ef3 = [DLExercise exerciseWithPrompt:@"Select the correct translation"
                                            question:@"An apple"
                                             options:@[@"Una manzana", @"Un café", @"Un queso", @"Un pescado"]
                                       correctAnswer:@"Una manzana"];
    DLLesson *lf1 = [DLLesson lessonWithId:@"es_fd_l1" title:@"Breakfast" exercises:@[ef1, ef2, ef3]];
    DLSkill *s2 = [DLSkill skillWithId:@"es_fd" title:@"Food & Drink" iconEmoji:@"" category:@"Unit 1" lessons:@[lf1]];

    // 3. Animals
    DLExercise *ea1 = [DLExercise exerciseWithPrompt:@"Select the translation for 'The cat'"
                                            question:@"The cat"
                                             options:@[@"El gato", @"El perro", @"El caballo", @"El pájaro"]
                                       correctAnswer:@"El gato"];
    DLExercise *ea2 = [DLExercise exerciseWithPrompt:@"Select the translation for 'The dog'"
                                            question:@"The dog"
                                             options:@[@"El perro", @"El gato", @"El oso", @"El pato"]
                                       correctAnswer:@"El perro"];
    DLLesson *la1 = [DLLesson lessonWithId:@"es_an_l1" title:@"Pets" exercises:@[ea1, ea2]];
    DLSkill *s3 = [DLSkill skillWithId:@"es_an" title:@"Animals" iconEmoji:@"" category:@"Unit 1" lessons:@[la1]];

    // 4. Travel
    DLExercise *et1 = [DLExercise exerciseWithPrompt:@"Where is the hotel?"
                                            question:@"Where is the hotel?"
                                             options:@[@"¿Dónde está el hotel?", @"¿Dónde está el baño?", @"El hotel grande", @"Aquí está el taxi"]
                                       correctAnswer:@"¿Dónde está el hotel?"];
    DLExercise *et2 = [DLExercise wordOrderExerciseWithPrompt:@"Tap words in correct order"
                                                     question:@"I need a taxi"
                                                    wordTiles:@[@"Necesito", @"un", @"taxi", @"hotel", @"dónde"]
                                                correctAnswer:@"Necesito un taxi"];
    DLLesson *lt1 = [DLLesson lessonWithId:@"es_tr_l1" title:@"Navigation" exercises:@[et1, et2]];
    DLSkill *s4 = [DLSkill skillWithId:@"es_tr" title:@"Travel" iconEmoji:@"" category:@"Unit 2" lessons:@[lt1]];

    return [DLCourse courseWithId:@"es" name:@"Spanish" flagEmoji:@"ES" targetLanguage:@"Spanish" skills:@[s1, s2, s3, s4]];
}

+ (DLCourse *)buildFrenchCourse {
    DLExercise *e1 = [DLExercise exerciseWithPrompt:@"Select the translation for 'Hello'"
                                           question:@"Hello / Good day"
                                            options:@[@"Bonjour", @"Bonsoir", @"Merci", @"Au revoir"]
                                      correctAnswer:@"Bonjour"];
    DLExercise *e2 = [DLExercise exerciseWithPrompt:@"Select the translation for 'Please'"
                                           question:@"Please"
                                            options:@[@"S'il vous plaît", @"De rien", @"Pardon", @"Salut"]
                                      correctAnswer:@"S'il vous plaît"];
    DLLesson *l1 = [DLLesson lessonWithId:@"fr_b1_l1" title:@"Greetings" exercises:@[e1, e2]];
    DLSkill *s1 = [DLSkill skillWithId:@"fr_b1" title:@"Basics 1" iconEmoji:@"" category:@"Unit 1" lessons:@[l1]];

    DLExercise *e3 = [DLExercise exerciseWithPrompt:@"Select the translation for 'The cheese'"
                                           question:@"The cheese"
                                            options:@[@"Le fromage", @"Le pain", @"Le vin", @"L'eau"]
                                      correctAnswer:@"Le fromage"];
    DLLesson *l2 = [DLLesson lessonWithId:@"fr_fd_l1" title:@"Café" exercises:@[e3]];
    DLSkill *s2 = [DLSkill skillWithId:@"fr_fd" title:@"Food" iconEmoji:@"" category:@"Unit 1" lessons:@[l2]];

    return [DLCourse courseWithId:@"fr" name:@"French" flagEmoji:@"FR" targetLanguage:@"French" skills:@[s1, s2]];
}

+ (DLCourse *)buildGermanCourse {
    DLExercise *e1 = [DLExercise exerciseWithPrompt:@"Select the translation for 'Hello'"
                                           question:@"Hello"
                                            options:@[@"Hallo", @"Tschüss", @"Danke", @"Bitte"]
                                      correctAnswer:@"Hallo"];
    DLExercise *e2 = [DLExercise exerciseWithPrompt:@"Select the translation for 'Thank you'"
                                           question:@"Thank you"
                                            options:@[@"Danke", @"Bitte", @"Guten Tag", @"Nein"]
                                      correctAnswer:@"Danke"];
    DLLesson *l1 = [DLLesson lessonWithId:@"de_b1_l1" title:@"Greetings" exercises:@[e1, e2]];
    DLSkill *s1 = [DLSkill skillWithId:@"de_b1" title:@"Basics 1" iconEmoji:@"" category:@"Unit 1" lessons:@[l1]];

    return [DLCourse courseWithId:@"de" name:@"German" flagEmoji:@"DE" targetLanguage:@"German" skills:@[s1]];
}

+ (DLCourse *)buildCzechCourse {
    DLExercise *e1 = [DLExercise exerciseWithPrompt:@"Select the translation for 'Hello'"
                                           question:@"Hello"
                                            options:@[@"Ahoj", @"Dobrý den", @"Děkuji", @"Prosím"]
                                      correctAnswer:@"Ahoj"];
    DLExercise *e2 = [DLExercise exerciseWithPrompt:@"Select the translation for 'Thank you'"
                                           question:@"Thank you"
                                            options:@[@"Děkuji", @"Prosím", @"Na shledanou", @"Dobré ráno"]
                                      correctAnswer:@"Děkuji"];
    DLExercise *e3 = [DLExercise wordOrderExerciseWithPrompt:@"Tap words in correct order"
                                                    question:@"Good morning, how are you?"
                                                   wordTiles:@[@"Dobré", @"ráno,", @"jak", @"se", @"máš?", @"večer"]
                                               correctAnswer:@"Dobré ráno, jak se máš?"];
    DLLesson *l1 = [DLLesson lessonWithId:@"cs_b1_l1" title:@"Základy 1" exercises:@[e1, e2, e3]];
    DLSkill *s1 = [DLSkill skillWithId:@"cs_b1" title:@"Základy" iconEmoji:@"" category:@"Lekce 1" lessons:@[l1]];

    DLExercise *e4 = [DLExercise exerciseWithPrompt:@"Select the translation for 'The beer'"
                                           question:@"The beer"
                                            options:@[@"Pivo", @"Voda", @"Káva", @"Chléb"]
                                      correctAnswer:@"Pivo"];
    DLLesson *l2 = [DLLesson lessonWithId:@"cs_fd_l1" title:@"Jídlo a Pití" exercises:@[e4]];
    DLSkill *s2 = [DLSkill skillWithId:@"cs_fd" title:@"Restaurace" iconEmoji:@"" category:@"Lekce 1" lessons:@[l2]];

    return [DLCourse courseWithId:@"cs" name:@"Czech" flagEmoji:@"CS" targetLanguage:@"Czech" skills:@[s1, s2]];
}

+ (DLCourse *)buildJapaneseCourse {
    DLExercise *e1 = [DLExercise exerciseWithPrompt:@"Select the translation for 'Hello'"
                                           question:@"Hello / Good day"
                                            options:@[@"Konnichiwa (こんにちは)", @"Arigatou (ありがとう)", @"Sayonara (さようなら)", @"Hai (はい)"]
                                      correctAnswer:@"Konnichiwa (こんにちは)"];
    DLExercise *e2 = [DLExercise exerciseWithPrompt:@"Select the translation for 'Thank you'"
                                           question:@"Thank you"
                                            options:@[@"Arigatou (ありがとう)", @"Gomen (ごめん)", @"Oyasumi (おやすみ)", @"Iie (いいえ)"]
                                      correctAnswer:@"Arigatou (ありがとう)"];
    DLLesson *l1 = [DLLesson lessonWithId:@"ja_b1_l1" title:@"Greetings" exercises:@[e1, e2]];
    DLSkill *s1 = [DLSkill skillWithId:@"ja_b1" title:@"Basics 1" iconEmoji:@"" category:@"Unit 1" lessons:@[l1]];

    return [DLCourse courseWithId:@"ja" name:@"Japanese" flagEmoji:@"JA" targetLanguage:@"Japanese" skills:@[s1]];
}

+ (NSArray *)flashcardsForCourse:(NSString *)courseId {
    if ([courseId isEqualToString:@"cs"]) {
        return @[
            @{@"front": @"Ahoj", @"back": @"Hello / Hi"},
            @{@"front": @"Děkuji", @"back": @"Thank you"},
            @{@"front": @"Prosím", @"back": @"Please / You're welcome"},
            @{@"front": @"Dobrý den", @"back": @"Good day"},
            @{@"front": @"Pivo", @"back": @"Beer"},
            @{@"front": @"Voda", @"back": @"Water"},
            @{@"front": @"Chléb", @"back": @"Bread"},
            @{@"front": @"Jak se máš?", @"back": @"How are you?"}
        ];
    } else if ([courseId isEqualToString:@"fr"]) {
        return @[
            @{@"front": @"Bonjour", @"back": @"Hello"},
            @{@"front": @"Merci beaucoup", @"back": @"Thank you very much"},
            @{@"front": @"S'il vous plaît", @"back": @"Please"},
            @{@"front": @"Le pain", @"back": @"Bread"},
            @{@"front": @"Le fromage", @"back": @"Cheese"},
            @{@"front": @"Au revoir", @"back": @"Goodbye"}
        ];
    } else if ([courseId isEqualToString:@"de"]) {
        return @[
            @{@"front": @"Hallo", @"back": @"Hello"},
            @{@"front": @"Danke schön", @"back": @"Thank you very much"},
            @{@"front": @"Bitte", @"back": @"Please / You're welcome"},
            @{@"front": @"Das Brot", @"back": @"Bread"},
            @{@"front": @"Das Wasser", @"back": @"Water"},
            @{@"front": @"Auf Wiedersehen", @"back": @"Goodbye"}
        ];
    } else if ([courseId isEqualToString:@"ja"]) {
        return @[
            @{@"front": @"Konnichiwa (こんにちは)", @"back": @"Hello"},
            @{@"front": @"Arigatou (ありがとう)", @"back": @"Thank you"},
            @{@"front": @"Hai (はい)", @"back": @"Yes"},
            @{@"front": @"Iie (いいえ)", @"back": @"No"},
            @{@"front": @"Sayonara (さようなら)", @"back": @"Goodbye"}
        ];
    } else {
        // Spanish default
        return @[
            @{@"front": @"Hola", @"back": @"Hello"},
            @{@"front": @"Gracias", @"back": @"Thank you"},
            @{@"front": @"Por favor", @"back": @"Please"},
            @{@"front": @"Buenos días", @"back": @"Good morning"},
            @{@"front": @"Buenas noches", @"back": @"Good night"},
            @{@"front": @"El gato", @"back": @"The cat"},
            @{@"front": @"El perro", @"back": @"The dog"},
            @{@"front": @"El agua", @"back": @"The water"},
            @{@"front": @"La manzana", @"back": @"The apple"},
            @{@"front": @"¿Dónde está el baño?", @"back": @"Where is the bathroom?"}
        ];
    }
}

@end
