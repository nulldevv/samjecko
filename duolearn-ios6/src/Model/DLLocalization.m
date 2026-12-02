#import "DLLocalization.h"
#import "DLUserProgress.h"

NSString * const kDLLanguageDidChangeNotification = @"kDLLanguageDidChangeNotification";

static NSMutableDictionary *sSupportedDirections = nil;

@implementation DLLocalization

+ (void)initialize {
    if (self == [DLLocalization class]) {
        sSupportedDirections = [@{
            @"en": @[@"es", @"fr", @"de", @"ja", @"it", @"ko", @"zh", @"ru", @"pt", @"ar", @"tr", @"nl", @"sv", @"el", @"hi", @"pl", @"no", @"vi", @"ga", @"he", @"uk", @"id", @"fi", @"ro", @"da", @"cs", @"hu", @"cy", @"yi", @"gd", @"la", @"haw", @"eo", @"zu", @"sw", @"ht", @"nv", @"hv", @"tlh"],
            @"cs": @[@"en"],
            @"es": @[@"en", @"fr", @"it", @"pt", @"de", @"ru", @"ca", @"gn", @"eo", @"sv"],
            @"fr": @[@"en", @"es", @"de", @"it", @"pt", @"eo"],
            @"de": @[@"en", @"es", @"fr", @"it"],
            @"ru": @[@"en", @"de", @"fr", @"es"],
            @"pl": @[@"en"],
            @"uk": @[@"en"],
            @"it": @[@"en", @"fr", @"de", @"es"],
            @"pt": @[@"en", @"es", @"fr", @"de", @"it", @"eo"],
            @"nl": @[@"en", @"de", @"fr"],
            @"tr": @[@"en", @"de", @"ru"],
            @"ja": @[@"en", @"ko", @"zh", @"fr"],
            @"ko": @[@"en", @"ja"],
            @"zh": @[@"en", @"ja", @"ko", @"fr", @"es", @"it"],
            @"ar": @[@"en", @"fr", @"de", @"sv"],
            @"hu": @[@"en", @"de"],
            @"ro": @[@"en"],
            @"el": @[@"en"],
            @"sv": @[@"en"],
            @"hi": @[@"en"],
            @"vi": @[@"en", @"zh"],
            @"id": @[@"en"],
            @"th": @[@"en"],
            @"tl": @[@"en"],
            @"bn": @[@"en"],
            @"te": @[@"en"],
            @"ta": @[@"en"]
        } mutableCopy];
    }
}

+ (void)updateSupportedDirections:(NSDictionary *)directions {
    if (![directions isKindOfClass:[NSDictionary class]]) return;
    @synchronized (sSupportedDirections) {
        for (NSString *k in directions) {
            id val = directions[k];
            if ([val isKindOfClass:[NSArray class]]) {
                sSupportedDirections[[k lowercaseString]] = val;
            }
        }
    }
}

+ (BOOL)isDirectionNativelySupportedFrom:(NSString *)fromLang learning:(NSString *)learningLang {
    if (!fromLang.length || !learningLang.length) return NO;
    NSString *f = [fromLang lowercaseString];
    NSString *l = [learningLang lowercaseString];
    if ([f isEqualToString:@"zv"] || [f isEqualToString:@"zs"]) f = @"zh";
    if ([l isEqualToString:@"no-bo"]) l = @"no";
    @synchronized (sSupportedDirections) {
        NSArray *targets = sSupportedDirections[f];
        if ([targets containsObject:l]) return YES;
        if ([l isEqualToString:@"no"] && [targets containsObject:@"no-BO"]) return YES;
    }
    return NO;
}

+ (NSString *)currentUILanguageCode {
    NSString *ui = [DLUserProgress sharedProgress].activeFromLanguage;
    if (ui.length >= 2) {
        NSString *low = [[ui substringToIndex:2] lowercaseString];
        return low;
    }
    NSString *pref = [[NSLocale preferredLanguages] firstObject] ?: @"en";
    if (pref.length >= 2) {
        return [[pref substringToIndex:2] lowercaseString];
    }
    return @"en";
}

+ (NSDictionary *)translationsTable {
    static NSDictionary *table = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        table = @{
            @"tab_courses": @{
                @"cs": @"Kurzy", @"en": @"Learn", @"de": @"Lernen", @"es": @"Aprender",
                @"fr": @"Cours", @"ru": @"Курсы", @"pl": @"Kursy", @"uk": @"Курси",
                @"it": @"Corsi", @"pt": @"Aprender", @"nl": @"Leren", @"tr": @"Kurslar",
                @"ja": @"コース", @"ko": @"학습", @"zh": @"课程", @"ar": @"الدروس",
                @"hu": @"Tanulás", @"ro": @"Cursuri", @"el": @"Μαθήματα", @"sv": @"Kurser",
                @"hi": @"कोर्स", @"vi": @"Học", @"id": @"Belajar"
            },
            @"tab_words": @{
                @"cs": @"Slova", @"en": @"Words", @"de": @"Wörter", @"es": @"Palabras",
                @"fr": @"Mots", @"ru": @"Слова", @"pl": @"Słowa", @"uk": @"Слова",
                @"it": @"Parole", @"pt": @"Palavras", @"nl": @"Woorden", @"tr": @"Kelimeler",
                @"ja": @"単語", @"ko": @"단어", @"zh": @"词汇", @"ar": @"الكلمات",
                @"hu": @"Szavak", @"ro": @"Cuvinte", @"el": @"Λέξεις", @"sv": @"Ord",
                @"hi": @"शब्द", @"vi": @"Từ vựng", @"id": @"Kata"
            },
            @"tab_profile": @{
                @"cs": @"Profil", @"en": @"Profile", @"de": @"Profil", @"es": @"Perfil",
                @"fr": @"Profil", @"ru": @"Профиль", @"pl": @"Profil", @"uk": @"Профіль",
                @"it": @"Profilo", @"pt": @"Perfil", @"nl": @"Profiel", @"tr": @"Profil",
                @"ja": @"プロフィール", @"ko": @"프로필", @"zh": @"档案", @"ar": @"الملف",
                @"hu": @"Profil", @"ro": @"Profil", @"el": @"Προφίλ", @"sv": @"Profil",
                @"hi": @"प्रोफ़ाइल", @"vi": @"Hồ sơ", @"id": @"Profil"
            },
            @"tab_settings": @{
                @"cs": @"Volby", @"en": @"Settings", @"de": @"Optionen", @"es": @"Ajustes",
                @"fr": @"Options", @"ru": @"Опции", @"pl": @"Opcje", @"uk": @"Опції",
                @"it": @"Opzioni", @"pt": @"Ajustes", @"nl": @"Opties", @"tr": @"Ayarlar",
                @"ja": @"設定", @"ko": @"설정", @"zh": @"设置", @"ar": @"الإعدادات",
                @"hu": @"Opciók", @"ro": @"Opțiuni", @"el": @"Ρυθμίσεις", @"sv": @"Val",
                @"hi": @"सेटिंग", @"vi": @"Cài đặt", @"id": @"Opsi"
            },
            @"nav_language": @{
                @"cs": @"Jazyk", @"en": @"Course", @"de": @"Sprache", @"es": @"Idioma",
                @"fr": @"Langue", @"ru": @"Язык", @"pl": @"Język", @"uk": @"Мова",
                @"it": @"Lingua", @"pt": @"Idioma", @"nl": @"Taal", @"tr": @"Dil",
                @"ja": @"言語", @"ko": @"언어", @"zh": @"语言", @"ar": @"اللغة",
                @"hu": @"Nyelv", @"ro": @"Limbă", @"el": @"Γλώσσα", @"sv": @"Språk"
            },
            @"nav_practice": @{
                @"cs": @"Trénink", @"en": @"Practice", @"de": @"Üben", @"es": @"Práctica",
                @"fr": @"Réviser", @"ru": @"Тренировка", @"pl": @"Trening", @"uk": @"Тренування",
                @"it": @"Ripasso", @"pt": @"Praticar", @"nl": @"Oefenen", @"tr": @"Alıştırma",
                @"ja": @"練習", @"ko": @"연습", @"zh": @"练习", @"ar": @"تدريب",
                @"hu": @"Gyakorlás", @"ro": @"Exersare", @"el": @"Εξάσκηση", @"sv": @"Träna"
            },
            @"landing_subtitle": @{
                @"cs": @"Uč se živé kurzy Duolingo zdarma na iOS 5–10",
                @"en": @"Learn live Duolingo courses for free on iOS 5–10",
                @"de": @"Lerne echte Duolingo-Kurse kostenlos auf iOS 5–10",
                @"es": @"Aprende cursos reales de Duolingo gratis en iOS 5–10",
                @"fr": @"Apprenez les vrais cours Duolingo gratuitement sur iOS 5–10",
                @"ru": @"Учите реальные курсы Duolingo бесплатно на iOS 5–10",
                @"pl": @"Ucz się prawdziwych kursów Duolingo za darmo na iOS 5–10",
                @"uk": @"Вивчайте реальні курси Duolingo безкоштовно на iOS 5–10",
                @"it": @"Impara veri corsi Duolingo gratis su iOS 5–10",
                @"pt": @"Aprenda cursos reais do Duolingo grátis no iOS 5–10"
            },
            @"landing_get_started": @{
                @"cs": @"Začít — Vybrat jazyk",
                @"en": @"Get Started — Choose Language",
                @"de": @"Los geht's — Sprache wählen",
                @"es": @"Empezar — Elegir idioma",
                @"fr": @"Commencer — Choisir la langue",
                @"ru": @"Начать — Выбрать язык",
                @"pl": @"Rozpocznij — Wybierz język",
                @"uk": @"Почати — Обрати мову",
                @"it": @"Inizia — Scegli lingua",
                @"pt": @"Começar — Escolher idioma"
            },
            @"landing_have_account": @{
                @"cs": @"Už mám účet — Přihlásit se",
                @"en": @"I Already Have an Account — Sign In",
                @"de": @"Ich habe bereits ein Konto — Anmelden",
                @"es": @"Ya tengo una cuenta — Iniciar sesión",
                @"fr": @"J'ai déjà un compte — Connexion",
                @"ru": @"У меня уже есть аккаунт — Войти",
                @"pl": @"Mam już konto — Zaloguj się",
                @"uk": @"Вже маю акаунт — Увійти",
                @"it": @"Ho già un account — Accedi",
                @"pt": @"Já tenho uma conta — Entrar"
            },
            @"landing_i_speak": @{
                @"cs": @"Jakým jazykem mluvíš? (Mluvím...)",
                @"en": @"What language do you speak? (I speak...)",
                @"de": @"Welche Sprache sprichst du?",
                @"es": @"¿Qué idioma hablas?",
                @"fr": @"Quelle langue parlez-vous ?",
                @"ru": @"На каком языке вы говорите?",
                @"pl": @"Jakim językiem mówisz?",
                @"uk": @"Якою мовою ви розмовляєте?",
                @"it": @"Che lingua parli?",
                @"pt": @"Que idioma você fala?"
            },
            @"landing_i_want_to_learn": @{
                @"cs": @"Jaký jazyk se chceš učit? (Všechny jazyky Duolingo)",
                @"en": @"What do you want to learn? (All Duolingo Languages)",
                @"de": @"Was möchtest du lernen? (Alle Duolingo-Sprachen)",
                @"es": @"¿Qué idioma quieres aprender? (Todos los idiomas)",
                @"fr": @"Que voulez-vous apprendre ? (Toutes les langues)",
                @"ru": @"Какой язык вы хотите учить? (Все языки Duolingo)",
                @"pl": @"Czego chcesz się uczyć? (Wszystkie języki Duolingo)",
                @"uk": @"Яку мову ви хочете вивчати?",
                @"it": @"Cosa vuoi imparare? (Tutte le lingue)",
                @"pt": @"O que você quer aprender?"
            },
            @"landing_native_courses": @{
                @"cs": @"Kurzy přímo v tvém jazyce",
                @"en": @"Courses in Your Language",
                @"de": @"Kurse in deiner Sprache",
                @"es": @"Cursos en tu idioma",
                @"fr": @"Cours dans votre langue",
                @"ru": @"Курсы на вашем языке",
                @"pl": @"Kursy w Twoim języku",
                @"uk": @"Курси вашою мовою"
            },
            @"landing_all_duolingo_courses": @{
                @"cs": @"Všechny ostatní jazyky Duolingo (mezinárodní osnova)",
                @"en": @"All Other Duolingo Languages",
                @"de": @"Alle weiteren Duolingo-Sprachen",
                @"es": @"Todos los demás idiomas de Duolingo",
                @"fr": @"Toutes les autres langues Duolingo",
                @"ru": @"Все остальные языки Duolingo",
                @"pl": @"Wszystkie pozostałe języki Duolingo",
                @"uk": @"Усі інші мови Duolingo"
            },
            @"loading_curriculum": @{
                @"cs": @"Načítám reálnou osnovu ze serveru Duolingo...",
                @"en": @"Loading real curriculum from Duolingo server...",
                @"de": @"Lade echten Lehrplan vom Duolingo-Server...",
                @"es": @"Cargando plan de estudios real de Duolingo...",
                @"fr": @"Chargement du programme réel depuis Duolingo...",
                @"ru": @"Загрузка реальной программы с сервера Duolingo...",
                @"pl": @"Ładowanie prawdziwego programu z serwera Duolingo..."
            },
            @"loading_lesson": @{
                @"cs": @"Generuji živou lekci ze serveru...",
                @"en": @"Generating live lesson from server...",
                @"de": @"Erstelle Live-Lektion vom Server...",
                @"es": @"Generando lección en vivo del servidor...",
                @"fr": @"Génération de la leçon en direct...",
                @"ru": @"Создание живого урока с сервера..."
            },
            @"level_format": @{
                @"cs": @"Úroveň %ld/%ld",
                @"en": @"Level %ld/%ld",
                @"de": @"Stufe %ld/%ld",
                @"es": @"Nivel %ld/%ld",
                @"fr": @"Niveau %ld/%ld",
                @"ru": @"Уровень %ld/%ld",
                @"pl": @"Poziom %ld/%ld"
            },
            @"lessons_live_format": @{
                @"cs": @"%ld lekcí • Live",
                @"en": @"%ld lessons • Live",
                @"de": @"%ld Lektionen • Live",
                @"es": @"%ld lecciones • Live",
                @"fr": @"%ld leçons • Live",
                @"ru": @"%ld уроков • Live",
                @"pl": @"%ld lekcji • Live"
            },
            @"check_btn": @{
                @"cs": @"ZKONTROLOVAT", @"en": @"CHECK", @"de": @"PRÜFEN", @"es": @"COMPROBAR",
                @"fr": @"VÉRIFIER", @"ru": @"ПРОВЕРИТЬ", @"pl": @"SPRAWDŹ", @"uk": @"ПЕРЕВІРИТИ",
                @"it": @"CONTROLLA", @"pt": @"VERIFICAR"
            },
            @"continue_btn": @{
                @"cs": @"POKRAČOVAT", @"en": @"CONTINUE", @"de": @"WEITER", @"es": @"CONTINUAR",
                @"fr": @"CONTINUER", @"ru": @"ПРОДОЛЖИТЬ", @"pl": @"DALEJ", @"uk": @"ПРОДОВЖИТИ",
                @"it": @"CONTINUA", @"pt": @"CONTINUAR"
            },
            @"got_it_btn": @{
                @"cs": @"ROZUMÍM", @"en": @"GOT IT", @"de": @"VERSTANDEN", @"es": @"ENTENDIDO",
                @"fr": @"COMPRIS", @"ru": @"ПОНЯТНО", @"pl": @"ROZUMIEM", @"uk": @"ЗРОЗУМІЛО",
                @"it": @"CAPITO", @"pt": @"ENTENDI"
            },
            @"correct_msg": @{
                @"cs": @"Výborně! Správná odpověď!",
                @"en": @"Awesome! Correct answer!",
                @"de": @"Super! Richtige Antwort!",
                @"es": @"¡Excelente! ¡Respuesta correcta!",
                @"fr": @"Bravo ! Bonne réponse !",
                @"ru": @"Отлично! Правильный ответ!",
                @"pl": @"Świetnie! Poprawna odpowiedź!"
            },
            @"correct_solution": @{
                @"cs": @"Správné řešení:",
                @"en": @"Correct solution:",
                @"de": @"Richtige Lösung:",
                @"es": @"Solución correcta:",
                @"fr": @"Bonne réponse :",
                @"ru": @"Правильный ответ:",
                @"pl": @"Poprawne rozwiązanie:"
            },
            @"lesson_complete": @{
                @"cs": @"Lekce dokončena!",
                @"en": @"Lesson Complete!",
                @"de": @"Lektion abgeschlossen!",
                @"es": @"¡Lección completada!",
                @"fr": @"Leçon terminée !",
                @"ru": @"Урок завершён!",
                @"pl": @"Lekcja ukończona!"
            },
            @"flashcards_seg": @{
                @"cs": @"Kartičky", @"en": @"Flashcards", @"de": @"Karten", @"es": @"Tarjetas",
                @"fr": @"Cartes", @"ru": @"Карточки", @"pl": @"Fiszki"
            },
            @"guidebooks_seg": @{
                @"cs": @"Příručky (Units)", @"en": @"Guidebooks", @"de": @"Leitfäden", @"es": @"Guías",
                @"fr": @"Guides", @"ru": @"Справочники", @"pl": @"Przewodniki"
            },
            @"tap_to_flip": @{
                @"cs": @"Klepni na kartu pro překlad",
                @"en": @"Tap card to see translation",
                @"de": @"Tippe auf die Karte für die Übersetzung",
                @"es": @"Toca la tarjeta para ver la traducción",
                @"fr": @"Touchez la carte pour voir la traduction",
                @"ru": @"Нажмите на карточку для перевода",
                @"pl": @"Dotknij karty, aby zobaczyć tłumaczenie"
            },
            @"pronunciation": @{
                @"cs": @"  Výslovnost", @"en": @"  Pronounce", @"de": @"  Aussprache", @"es": @"  Pronunciar",
                @"fr": @"  Prononcer", @"ru": @"  Произношение", @"pl": @"  Wymowa"
            },
            @"review_again": @{
                @"cs": @"Zopakovat", @"en": @"Again", @"de": @"Nochmal", @"es": @"Otra vez",
                @"fr": @"Revoir", @"ru": @"Повторить", @"pl": @"Powtórz"
            },
            @"know_it": @{
                @"cs": @"Umím", @"en": @"Got It", @"de": @"Kann ich", @"es": @"Lo sé",
                @"fr": @"Je sais", @"ru": @"Знаю", @"pl": @"Umiem"
            },
            @"account_btn": @{
                @"cs": @"Účet", @"en": @"Account", @"de": @"Konto", @"es": @"Cuenta",
                @"fr": @"Compte", @"ru": @"Аккаунт", @"pl": @"Konto"
            },
            @"not_logged_in": @{
                @"cs": @"Nepřihlášen", @"en": @"Not signed in", @"de": @"Nicht angemeldet", @"es": @"Sin sesión",
                @"fr": @"Non connecté", @"ru": @"Не выполнен вход", @"pl": @"Niezalogowany"
            },
            @"login_title": @{
                @"cs": @"Přihlášení k účtu Duolingo",
                @"en": @"Sign In to Duolingo",
                @"de": @"Bei Duolingo anmelden",
                @"es": @"Iniciar sesión en Duolingo",
                @"fr": @"Connexion à Duolingo",
                @"ru": @"Вход в аккаунт Duolingo",
                @"pl": @"Logowanie do Duolingo"
            },
            @"login_prompt": @{
                @"cs": @"Zadej e-mail/uživatelské jméno a heslo (načte tvůj reálný postup):",
                @"en": @"Enter your username/email and password (loads your real progress):",
                @"de": @"Benutzername/E-Mail und Passwort eingeben:",
                @"es": @"Ingresa tu usuario/correo y contraseña:",
                @"fr": @"Entrez votre identifiant et mot de passe :",
                @"ru": @"Введите имя пользователя/email и пароль:"
            },
            @"sync_public_title": @{
                @"cs": @"Načíst reálný postup (@jméno)",
                @"en": @"Load Real Progress (@username)",
                @"de": @"Echten Fortschritt laden (@Name)",
                @"es": @"Cargar progreso real (@usuario)",
                @"fr": @"Charger la progression (@pseudo)",
                @"ru": @"Загрузить реальный прогресс (@имя)"
            },
            @"cancel": @{
                @"cs": @"Zrušit", @"en": @"Cancel", @"de": @"Abbrechen", @"es": @"Cancelar",
                @"fr": @"Annuler", @"ru": @"Отмена", @"pl": @"Anuluj"
            },
            @"sign_in": @{
                @"cs": @"Přihlásit", @"en": @"Sign In", @"de": @"Anmelden", @"es": @"Entrar",
                @"fr": @"Connexion", @"ru": @"Войти", @"pl": @"Zaloguj"
            },
            @"settings_change_course": @{
                @"cs": @"Změnit jazyk / kurz (Landing)",
                @"en": @"Change Language / Course",
                @"de": @"Sprache / Kurs ändern",
                @"es": @"Cambiar idioma / curso",
                @"fr": @"Changer de langue / cours",
                @"ru": @"Сменить язык / курс",
                @"pl": @"Zmień język / kurs"
            },
            @"settings_sound": @{
                @"cs": @"Zvukové efekty a výslovnost",
                @"en": @"Sound Effects & TTS Audio",
                @"de": @"Soundeffekte & Aussprache",
                @"es": @"Efectos de sonido y voz",
                @"fr": @"Effets sonores et voix",
                @"ru": @"Звуковые эффекты и озвучка",
                @"pl": @"Efekty dźwiękowe i wymowa"
            },
            @"settings_reset": @{
                @"cs": @"Smazat lokální postup a odhlásit",
                @"en": @"Reset Local Progress & Sign Out",
                @"de": @"Fortschritt zurücksetzen & Abmelden",
                @"es": @"Restablecer progreso y cerrar sesión",
                @"fr": @"Réinitialiser et se déconnecter",
                @"ru": @"Сбросить прогресс и выйти",
                @"pl": @"Zresetuj postęp i wyloguj"
            }
        };
    });
    return table;
}

+ (NSString *)stringForKey:(NSString *)key {
    if (!key) return @"";
    NSDictionary *table = [self translationsTable];
    NSDictionary *entry = table[key];
    if (!entry) return key;
    NSString *lang = [self currentUILanguageCode];
    if (entry[lang]) return entry[lang];
    if ([lang isEqualToString:@"sk"] && entry[@"cs"]) return entry[@"cs"];
    return entry[@"en"] ?: (entry[@"cs"] ?: key);
}

+ (NSArray *)allFromLanguages {
    // All 28 Duolingo interface ("I speak...") languages
    return @[
        @{@"code": @"cs", @"nativeName": @"Čeština",            @"enName": @"Czech"},
        @{@"code": @"en", @"nativeName": @"English",            @"enName": @"English"},
        @{@"code": @"de", @"nativeName": @"Deutsch",            @"enName": @"German"},
        @{@"code": @"es", @"nativeName": @"Español",            @"enName": @"Spanish"},
        @{@"code": @"fr", @"nativeName": @"Français",           @"enName": @"French"},
        @{@"code": @"pl", @"nativeName": @"Polski",             @"enName": @"Polish"},
        @{@"code": @"ru", @"nativeName": @"Русский",            @"enName": @"Russian"},
        @{@"code": @"uk", @"nativeName": @"Українська",         @"enName": @"Ukrainian"},
        @{@"code": @"it", @"nativeName": @"Italiano",           @"enName": @"Italian"},
        @{@"code": @"pt", @"nativeName": @"Português",          @"enName": @"Portuguese"},
        @{@"code": @"nl", @"nativeName": @"Nederlands",         @"enName": @"Dutch"},
        @{@"code": @"hu", @"nativeName": @"Magyar",             @"enName": @"Hungarian"},
        @{@"code": @"ro", @"nativeName": @"Română",             @"enName": @"Romanian"},
        @{@"code": @"tr", @"nativeName": @"Türkçe",             @"enName": @"Turkish"},
        @{@"code": @"el", @"nativeName": @"Ελληνικά",           @"enName": @"Greek"},
        @{@"code": @"sv", @"nativeName": @"Svenska",            @"enName": @"Swedish"},
        @{@"code": @"ja", @"nativeName": @"日本語",             @"enName": @"Japanese"},
        @{@"code": @"ko", @"nativeName": @"한국어",             @"enName": @"Korean"},
        @{@"code": @"zh", @"nativeName": @"中文 (简体/繁體)",    @"enName": @"Chinese"},
        @{@"code": @"ar", @"nativeName": @"العربية",            @"enName": @"Arabic"},
        @{@"code": @"hi", @"nativeName": @"हिन्दी",               @"enName": @"Hindi"},
        @{@"code": @"vi", @"nativeName": @"Tiếng Việt",         @"enName": @"Vietnamese"},
        @{@"code": @"id", @"nativeName": @"Bahasa Indonesia",   @"enName": @"Indonesian"},
        @{@"code": @"th", @"nativeName": @"ภาษาไทย",            @"enName": @"Thai"},
        @{@"code": @"tl", @"nativeName": @"Tagalog",            @"enName": @"Tagalog"},
        @{@"code": @"bn", @"nativeName": @"বাংলা",               @"enName": @"Bengali"},
        @{@"code": @"te", @"nativeName": @"తెలుగు",              @"enName": @"Telugu"},
        @{@"code": @"ta", @"nativeName": @"தமிழ்",               @"enName": @"Tamil"}
    ];
}

+ (NSArray *)masterDuolingoTargetCatalog {
    // Every single target language offered by Duolingo (42 languages)
    return @[
        @{@"code": @"en",  @"native": @"English",             @"cs": @"Angličtina",        @"en": @"English"},
        @{@"code": @"es",  @"native": @"Español",             @"cs": @"Španělština",       @"en": @"Spanish"},
        @{@"code": @"de",  @"native": @"Deutsch",             @"cs": @"Němčina",           @"en": @"German"},
        @{@"code": @"fr",  @"native": @"Français",            @"cs": @"Francouzština",     @"en": @"French"},
        @{@"code": @"it",  @"native": @"Italiano",            @"cs": @"Italština",         @"en": @"Italian"},
        @{@"code": @"ja",  @"native": @"日本語",              @"cs": @"Japonština",        @"en": @"Japanese"},
        @{@"code": @"ko",  @"native": @"한국어",              @"cs": @"Korejština",        @"en": @"Korean"},
        @{@"code": @"zh",  @"native": @"中文 (Mandarin)",      @"cs": @"Čínština",          @"en": @"Chinese"},
        @{@"code": @"ru",  @"native": @"Русский",             @"cs": @"Ruština",           @"en": @"Russian"},
        @{@"code": @"pt",  @"native": @"Português",           @"cs": @"Portugalština",     @"en": @"Portuguese"},
        @{@"code": @"cs",  @"native": @"Čeština",             @"cs": @"Čeština",           @"en": @"Czech"},
        @{@"code": @"pl",  @"native": @"Polski",              @"cs": @"Polština",          @"en": @"Polish"},
        @{@"code": @"uk",  @"native": @"Українська",          @"cs": @"Ukrajinština",      @"en": @"Ukrainian"},
        @{@"code": @"nl",  @"native": @"Nederlands",          @"cs": @"Holandština",       @"en": @"Dutch"},
        @{@"code": @"sv",  @"native": @"Svenska",             @"cs": @"Švédština",         @"en": @"Swedish"},
        @{@"code": @"no",  @"native": @"Norsk (Bokmål)",      @"cs": @"Norština",          @"en": @"Norwegian"},
        @{@"code": @"da",  @"native": @"Dansk",               @"cs": @"Dánština",          @"en": @"Danish"},
        @{@"code": @"fi",  @"native": @"Suomi",               @"cs": @"Finština",          @"en": @"Finnish"},
        @{@"code": @"el",  @"native": @"Ελληνικά",            @"cs": @"Řečtina",           @"en": @"Greek"},
        @{@"code": @"tr",  @"native": @"Türkçe",              @"cs": @"Turečtina",         @"en": @"Turkish"},
        @{@"code": @"ar",  @"native": @"العربية",             @"cs": @"Arabština",         @"en": @"Arabic"},
        @{@"code": @"he",  @"native": @"עברית",               @"cs": @"Hebrejština",       @"en": @"Hebrew"},
        @{@"code": @"hi",  @"native": @"हिन्दी",                @"cs": @"Hindština",         @"en": @"Hindi"},
        @{@"code": @"vi",  @"native": @"Tiếng Việt",          @"cs": @"Vietnamština",      @"en": @"Vietnamese"},
        @{@"code": @"id",  @"native": @"Bahasa Indonesia",    @"cs": @"Indonéština",       @"en": @"Indonesian"},
        @{@"code": @"hu",  @"native": @"Magyar",              @"cs": @"Maďarština",        @"en": @"Hungarian"},
        @{@"code": @"ro",  @"native": @"Română",              @"cs": @"Rumunština",        @"en": @"Romanian"},
        @{@"code": @"ca",  @"native": @"Català",              @"cs": @"Katalánština",      @"en": @"Catalan"},
        @{@"code": @"ga",  @"native": @"Gaeilge",             @"cs": @"Irština",           @"en": @"Irish"},
        @{@"code": @"gd",  @"native": @"Gàidhlig",            @"cs": @"Skotská gaelština", @"en": @"Scottish Gaelic"},
        @{@"code": @"cy",  @"native": @"Cymraeg",             @"cs": @"Velština",          @"en": @"Welsh"},
        @{@"code": @"la",  @"native": @"Latina",              @"cs": @"Latina",            @"en": @"Latin"},
        @{@"code": @"eo",  @"native": @"Esperanto",           @"cs": @"Esperanto",         @"en": @"Esperanto"},
        @{@"code": @"sw",  @"native": @"Kiswahili",           @"cs": @"Svahilština",       @"en": @"Swahili"},
        @{@"code": @"zu",  @"native": @"isiZulu",             @"cs": @"Zuluština",         @"en": @"Zulu"},
        @{@"code": @"ht",  @"native": @"Kreyòl ayisyen",      @"cs": @"Haitská kreolština",@"en": @"Haitian Creole"},
        @{@"code": @"haw", @"native": @"ʻŌlelo Hawaiʻi",      @"cs": @"Havajština",        @"en": @"Hawaiian"},
        @{@"code": @"nv",  @"native": @"Diné bizaad",         @"cs": @"Navažština",        @"en": @"Navajo"},
        @{@"code": @"yi",  @"native": @"ייִדיש",              @"cs": @"Jidiš",             @"en": @"Yiddish"},
        @{@"code": @"gn",  @"native": @"Avañe'ẽ (Guaraní)",   @"cs": @"Guaraní",           @"en": @"Guarani"},
        @{@"code": @"hv",  @"native": @"High Valyrian",       @"cs": @"Vznešená valyrijština", @"en": @"High Valyrian"},
        @{@"code": @"tlh", @"native": @"tlhIngan Hol",        @"cs": @"Klingonština",      @"en": @"Klingon"}
    ];
}

+ (NSString *)localizedLanguageNameForCode:(NSString *)code {
    if (!code.length) return @"";
    NSString *low = [[code lowercaseString] stringByReplacingOccurrencesOfString:@"no-bo" withString:@"no"];
    NSString *ui = [self currentUILanguageCode];
    for (NSDictionary *item in [self masterDuolingoTargetCatalog]) {
        if ([item[@"code"] isEqualToString:low]) {
            if ([ui isEqualToString:@"cs"] || [ui isEqualToString:@"sk"]) {
                return item[@"cs"];
            } else if ([ui isEqualToString:@"en"]) {
                return item[@"en"];
            }
            return [NSString stringWithFormat:@"%@ (%@)", item[@"native"], item[@"en"]];
        }
    }
    return [code uppercaseString];
}

+ (NSString *)nativeLanguageNameForCode:(NSString *)code {
    if (!code.length) return @"";
    NSString *low = [[code lowercaseString] stringByReplacingOccurrencesOfString:@"no-bo" withString:@"no"];
    for (NSDictionary *item in [self masterDuolingoTargetCatalog]) {
        if ([item[@"code"] isEqualToString:low]) {
            return item[@"native"];
        }
    }
    for (NSDictionary *item in [self allFromLanguages]) {
        if ([item[@"code"] isEqualToString:low]) {
            return item[@"nativeName"];
        }
    }
    return [code uppercaseString];
}

+ (NSArray *)allLearningLanguagesForFromLanguage:(NSString *)fromLang {
    NSString *f = [fromLang.length ? fromLang : @"en" lowercaseString];
    NSArray *master = [self masterDuolingoTargetCatalog];
    NSMutableArray *nativeList = [NSMutableArray array];
    NSMutableArray *otherList = [NSMutableArray array];

    for (NSDictionary *item in master) {
        NSString *code = item[@"code"];
        if ([code isEqualToString:f]) continue; // Don't learn same language as source unless desired
        BOOL isNativeDir = [self isDirectionNativelySupportedFrom:f learning:code];
        NSDictionary *entry = @{
            @"code": code,
            @"nativeName": item[@"native"],
            @"localizedName": [self localizedLanguageNameForCode:code],
            @"enName": item[@"en"],
            @"isNativeDirection": @(isNativeDir),
            @"courseId": [NSString stringWithFormat:@"%@_%@", f, code]
        };
        if (isNativeDir) {
            [nativeList addObject:entry];
        } else {
            [otherList addObject:entry];
        }
    }

    NSMutableArray *combined = [NSMutableArray arrayWithArray:nativeList];
    [combined addObjectsFromArray:otherList];
    return combined;
}

@end
