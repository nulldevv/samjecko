#import "DLLessonViewController.h"
#import "DLUserProgress.h"
#import "DLDuolingoClient.h"
#import "DLLocalization.h"
#import "DLIcons.h"
#import <AudioToolbox/AudioToolbox.h>
#import <QuartzCore/QuartzCore.h>

@interface DLLessonViewController ()

@property (nonatomic, strong) DLSkill *skill;
@property (nonatomic, strong) DLLesson *lesson;
@property (nonatomic, assign) NSInteger currentExerciseIndex;

@property (nonatomic, strong) UIProgressView *progressBar;
@property (nonatomic, strong) UILabel *heartsLabel;
@property (nonatomic, strong) UILabel *promptLabel;
@property (nonatomic, strong) UIButton *speakButton;
@property (nonatomic, strong) UILabel *questionLabel;

// Multiple choice options
@property (nonatomic, strong) UIView *optionsContainer;
@property (nonatomic, strong) NSMutableArray *optionButtons;
@property (nonatomic, assign) NSInteger selectedOptionIndex;

// Word order interactive elements
@property (nonatomic, strong) UIView *wordOrderContainer;
@property (nonatomic, strong) UIView *constructedSentenceBox;
@property (nonatomic, strong) NSMutableArray *constructedWords;
@property (nonatomic, strong) NSMutableArray *availableWords;
@property (nonatomic, strong) NSMutableArray *tileButtons;

// Bottom Check/Continue Button & Result Tray
@property (nonatomic, strong) UIButton *actionButton;
@property (nonatomic, strong) UIView *resultTray;
@property (nonatomic, strong) UILabel *resultStatusLabel;
@property (nonatomic, strong) UILabel *resultDetailLabel;
@property (nonatomic, assign) BOOL isShowingResult;
@property (nonatomic, assign) BOOL lastAnswerWasCorrect;

@end

@implementation DLLessonViewController

- (instancetype)initWithSkill:(DLSkill *)skill lesson:(DLLesson *)lesson {
    self = [super init];
    if (self) {
        _skill = skill;
        _lesson = lesson;
        _currentExerciseIndex = 0;
        _selectedOptionIndex = -1;
        _optionButtons = [[NSMutableArray alloc] init];
        _constructedWords = [[NSMutableArray alloc] init];
        _availableWords = [[NSMutableArray alloc] init];
        _tileButtons = [[NSMutableArray alloc] init];
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];

    self.title = self.lesson.title ?: @"Lekce";
    self.view.backgroundColor = [UIColor colorWithRed:0.96 green:0.97 blue:0.98 alpha:1.0];

    self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemStop
                                                                                          target:self
                                                                                          action:@selector(closeTapped)];

    UIView *heartWrap = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 56, 28)];
    UIImageView *heartIv = [[UIImageView alloc] initWithImage:[DLIcons heartIcon:CGSizeMake(16, 16)]];
    heartIv.frame = CGRectMake(4, 6, 16, 16);
    [heartWrap addSubview:heartIv];

    self.heartsLabel = [[UILabel alloc] initWithFrame:CGRectMake(24, 0, 30, 28)];
    self.heartsLabel.font = [UIFont boldSystemFontOfSize:15.0];
    self.heartsLabel.textColor = [UIColor whiteColor];
    self.heartsLabel.backgroundColor = [UIColor clearColor];
    [heartWrap addSubview:self.heartsLabel];

    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithCustomView:heartWrap];
    [self updateHeartsDisplay];

    // Top Progress Bar
    self.progressBar = [[UIProgressView alloc] initWithProgressViewStyle:UIProgressViewStyleDefault];
    self.progressBar.frame = CGRectMake(16, 10, self.view.bounds.size.width - 32, 10);
    self.progressBar.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    self.progressBar.progressTintColor = [UIColor colorWithRed:0.35 green:0.80 blue:0.1 alpha:1.0];
    [self.view addSubview:self.progressBar];

    // Prompt Label
    self.promptLabel = [[UILabel alloc] initWithFrame:CGRectMake(16, 28, self.view.bounds.size.width - 32, 20)];
    self.promptLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    self.promptLabel.font = [UIFont boldSystemFontOfSize:13.0];
    self.promptLabel.textColor = [UIColor grayColor];
    self.promptLabel.backgroundColor = [UIColor clearColor];
    [self.view addSubview:self.promptLabel];

    // Speaker Button (Vector Icon)
    self.speakButton = [UIButton buttonWithType:UIButtonTypeCustom];
    self.speakButton.frame = CGRectMake(16, 54, 42, 42);
    self.speakButton.backgroundColor = [UIColor colorWithRed:0.11 green:0.69 blue:0.96 alpha:1.0];
    self.speakButton.layer.cornerRadius = 21.0;
    [self.speakButton setImage:[DLIcons speakerIcon:CGSizeMake(22, 22) color:[UIColor whiteColor]] forState:UIControlStateNormal];
    [self.speakButton addTarget:self action:@selector(speakCurrentExercise) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:self.speakButton];

    // Question / Phrase Label
    self.questionLabel = [[UILabel alloc] initWithFrame:CGRectMake(66, 50, self.view.bounds.size.width - 82, 54)];
    self.questionLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    self.questionLabel.font = [UIFont boldSystemFontOfSize:19.0];
    self.questionLabel.textColor = [UIColor colorWithRed:0.15 green:0.15 blue:0.15 alpha:1.0];
    self.questionLabel.backgroundColor = [UIColor clearColor];
    self.questionLabel.numberOfLines = 3;
    [self.view addSubview:self.questionLabel];

    // Multiple Choice Container
    self.optionsContainer = [[UIView alloc] initWithFrame:CGRectMake(16, 112, self.view.bounds.size.width - 32, 230)];
    self.optionsContainer.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    [self.view addSubview:self.optionsContainer];

    // Word Order Container
    self.wordOrderContainer = [[UIView alloc] initWithFrame:CGRectMake(16, 112, self.view.bounds.size.width - 32, 240)];
    self.wordOrderContainer.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    [self.view addSubview:self.wordOrderContainer];

    [self setupWordOrderUI];
    [self setupResultTrayAndActionButton];

    [self loadCurrentExercise];
}

- (void)updateHeartsDisplay {
    self.heartsLabel.text = [NSString stringWithFormat:@"%ld", (long)[DLUserProgress sharedProgress].hearts];
}

- (void)speakCurrentExercise {
    if (self.currentExerciseIndex >= (NSInteger)self.lesson.exercises.count) return;
    DLExercise *ex = self.lesson.exercises[self.currentExerciseIndex];
    NSString *lang = [DLUserProgress sharedProgress].activeLearningLanguage ?: @"es";
    [[DLDuolingoClient sharedClient] playTTSUrl:ex.ttsUrl orWord:ex.question language:lang];
}

- (void)setupWordOrderUI {
    self.constructedSentenceBox = [[UIView alloc] initWithFrame:CGRectMake(0, 0, self.wordOrderContainer.bounds.size.width, 64)];
    self.constructedSentenceBox.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    self.constructedSentenceBox.backgroundColor = [UIColor whiteColor];
    self.constructedSentenceBox.layer.cornerRadius = 8.0;
    self.constructedSentenceBox.layer.borderWidth = 1.0;
    self.constructedSentenceBox.layer.borderColor = [UIColor colorWithWhite:0.8 alpha:1.0].CGColor;
    [self.wordOrderContainer addSubview:self.constructedSentenceBox];
}

- (void)setupResultTrayAndActionButton {
    CGFloat trayHeight = 100.0;
    self.resultTray = [[UIView alloc] initWithFrame:CGRectMake(0, self.view.bounds.size.height, self.view.bounds.size.width, trayHeight)];
    self.resultTray.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleTopMargin;

    self.resultStatusLabel = [[UILabel alloc] initWithFrame:CGRectMake(16, 8, self.view.bounds.size.width - 32, 22)];
    self.resultStatusLabel.font = [UIFont boldSystemFontOfSize:17.0];
    self.resultStatusLabel.backgroundColor = [UIColor clearColor];
    [self.resultTray addSubview:self.resultStatusLabel];

    self.resultDetailLabel = [[UILabel alloc] initWithFrame:CGRectMake(16, 30, self.view.bounds.size.width - 32, 36)];
    self.resultDetailLabel.font = [UIFont systemFontOfSize:13.0];
    self.resultDetailLabel.numberOfLines = 2;
    self.resultDetailLabel.backgroundColor = [UIColor clearColor];
    [self.resultTray addSubview:self.resultDetailLabel];

    [self.view addSubview:self.resultTray];

    self.actionButton = [UIButton buttonWithType:UIButtonTypeCustom];
    self.actionButton.frame = CGRectMake(20, self.view.bounds.size.height - 54, self.view.bounds.size.width - 40, 44);
    self.actionButton.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleTopMargin;
    self.actionButton.titleLabel.font = [UIFont boldSystemFontOfSize:16.0];
    [self.actionButton setTitle:DLLocalized(@"check_btn") forState:UIControlStateNormal];
    [DLIcons styleAquaButton:self.actionButton baseColor:[UIColor colorWithRed:0.25 green:0.68 blue:0.15 alpha:1.0]];
    [self.actionButton addTarget:self action:@selector(actionButtonTapped) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:self.actionButton];
}

- (void)loadCurrentExercise {
    _isShowingResult = NO;
    _selectedOptionIndex = -1;
    [self hideResultTrayAnimated:NO];

    if (self.currentExerciseIndex >= (NSInteger)self.lesson.exercises.count) {
        [self showLessonCompleteScreen];
        return;
    }

    CGFloat prog = (CGFloat)self.currentExerciseIndex / (CGFloat)self.lesson.exercises.count;
    [self.progressBar setProgress:prog animated:YES];

    DLExercise *ex = self.lesson.exercises[self.currentExerciseIndex];
    self.promptLabel.text = ex.prompt ?: @"";
    self.questionLabel.text = ex.question ?: @"";

    [self.actionButton setTitle:DLLocalized(@"check_btn") forState:UIControlStateNormal];
    [DLIcons styleAquaButton:self.actionButton baseColor:[UIColor colorWithRed:0.25 green:0.68 blue:0.15 alpha:1.0]];

    if (ex.type == DLExerciseTypeWordOrder) {
        self.optionsContainer.hidden = YES;
        self.wordOrderContainer.hidden = NO;
        [self renderWordTilesForExercise:ex];
    } else {
        self.wordOrderContainer.hidden = YES;
        self.optionsContainer.hidden = NO;
        [self renderMultipleChoiceOptions:ex];
    }

    if (ex.ttsUrl.length > 0) {
        [self speakCurrentExercise];
    }
}

- (void)renderMultipleChoiceOptions:(DLExercise *)ex {
    for (UIView *v in self.optionsContainer.subviews) {
        [v removeFromSuperview];
    }
    [self.optionButtons removeAllObjects];

    CGFloat btnH = 44.0;
    CGFloat gap = 8.0;
    for (NSInteger i = 0; i < (NSInteger)ex.options.count; i++) {
        UIButton *btn = [UIButton buttonWithType:UIButtonTypeCustom];
        btn.frame = CGRectMake(0, i * (btnH + gap), self.optionsContainer.bounds.size.width, btnH);
        btn.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        btn.layer.cornerRadius = 8.0;
        btn.layer.borderWidth = 1.5;
        btn.layer.borderColor = [UIColor colorWithWhite:0.8 alpha:1.0].CGColor;
        btn.backgroundColor = [UIColor whiteColor];
        btn.tag = i;

        [btn setTitle:ex.options[i] forState:UIControlStateNormal];
        [btn setTitleColor:[UIColor colorWithRed:0.2 green:0.2 blue:0.2 alpha:1.0] forState:UIControlStateNormal];
        btn.titleLabel.font = [UIFont boldSystemFontOfSize:15.0];
        btn.contentHorizontalAlignment = UIControlContentHorizontalAlignmentLeft;
        btn.contentEdgeInsets = UIEdgeInsetsMake(0, 16, 0, 16);

        [btn addTarget:self action:@selector(optionSelected:) forControlEvents:UIControlEventTouchUpInside];

        [self.optionsContainer addSubview:btn];
        [self.optionButtons addObject:btn];
    }
}

- (void)optionSelected:(UIButton *)sender {
    if (_isShowingResult) return;
    self.selectedOptionIndex = sender.tag;

    DLExercise *ex = self.lesson.exercises[self.currentExerciseIndex];
    if (self.selectedOptionIndex >= 0 && self.selectedOptionIndex < (NSInteger)ex.options.count) {
        NSString *opt = ex.options[self.selectedOptionIndex];
        NSString *optTts = ex.tileTtsMap[opt];
        if (optTts.length > 0) {
            [[DLDuolingoClient sharedClient] playTTSUrl:optTts orWord:nil language:nil];
        }
    }

    for (NSInteger i = 0; i < (NSInteger)self.optionButtons.count; i++) {
        UIButton *btn = self.optionButtons[i];
        if (i == self.selectedOptionIndex) {
            btn.layer.borderColor = [UIColor colorWithRed:0.35 green:0.75 blue:0.1 alpha:1.0].CGColor;
            btn.backgroundColor = [UIColor colorWithRed:0.92 green:0.98 blue:0.88 alpha:1.0];
            [btn setTitleColor:[UIColor colorWithRed:0.2 green:0.6 blue:0.0 alpha:1.0] forState:UIControlStateNormal];
        } else {
            btn.layer.borderColor = [UIColor colorWithWhite:0.8 alpha:1.0].CGColor;
            btn.backgroundColor = [UIColor whiteColor];
            [btn setTitleColor:[UIColor colorWithRed:0.2 green:0.2 blue:0.2 alpha:1.0] forState:UIControlStateNormal];
        }
    }
}

- (void)renderWordTilesForExercise:(DLExercise *)ex {
    [self.constructedWords removeAllObjects];
    [self.availableWords removeAllObjects];
    [self.availableWords addObjectsFromArray:ex.wordTiles];
    [self refreshWordTilesLayout];
}

- (void)refreshWordTilesLayout {
    for (UIView *v in self.constructedSentenceBox.subviews) {
        [v removeFromSuperview];
    }

    CGFloat curX = 6.0;
    CGFloat curY = 6.0;
    for (NSInteger i = 0; i < (NSInteger)self.constructedWords.count; i++) {
        NSString *w = self.constructedWords[i];
        CGSize sz = [w sizeWithFont:[UIFont boldSystemFontOfSize:13.0]];
        CGFloat wW = sz.width + 14.0;
        if (curX + wW > self.constructedSentenceBox.bounds.size.width - 6) {
            curX = 6.0;
            curY += 28.0;
        }
        UIButton *chip = [UIButton buttonWithType:UIButtonTypeCustom];
        chip.frame = CGRectMake(curX, curY, wW, 25);
        chip.layer.cornerRadius = 6.0;
        chip.backgroundColor = [UIColor colorWithRed:0.88 green:0.95 blue:1.0 alpha:1.0];
        chip.layer.borderColor = [UIColor colorWithRed:0.4 green:0.7 blue:0.95 alpha:1.0].CGColor;
        chip.layer.borderWidth = 1.0;
        [chip setTitle:w forState:UIControlStateNormal];
        [chip setTitleColor:[UIColor colorWithRed:0.1 green:0.3 blue:0.7 alpha:1.0] forState:UIControlStateNormal];
        chip.titleLabel.font = [UIFont boldSystemFontOfSize:13.0];
        chip.tag = i;
        [chip addTarget:self action:@selector(constructedWordTapped:) forControlEvents:UIControlEventTouchUpInside];
        [self.constructedSentenceBox addSubview:chip];
        curX += wW + 5.0;
    }

    for (UIView *v in self.wordOrderContainer.subviews) {
        if (v != self.constructedSentenceBox) {
            [v removeFromSuperview];
        }
    }

    CGFloat tileX = 2.0;
    CGFloat tileY = 72.0;
    for (NSInteger i = 0; i < (NSInteger)self.availableWords.count; i++) {
        NSString *w = self.availableWords[i];
        CGSize sz = [w sizeWithFont:[UIFont boldSystemFontOfSize:14.0]];
        CGFloat tW = sz.width + 18.0;
        if (tileX + tW > self.wordOrderContainer.bounds.size.width - 2) {
            tileX = 2.0;
            tileY += 36.0;
        }
        UIButton *tile = [UIButton buttonWithType:UIButtonTypeCustom];
        tile.frame = CGRectMake(tileX, tileY, tW, 32);
        tile.layer.cornerRadius = 7.0;
        tile.layer.borderWidth = 1.5;
        tile.layer.borderColor = [UIColor colorWithWhite:0.82 alpha:1.0].CGColor;
        tile.backgroundColor = [UIColor whiteColor];
        [tile setTitle:w forState:UIControlStateNormal];
        [tile setTitleColor:[UIColor colorWithRed:0.2 green:0.2 blue:0.2 alpha:1.0] forState:UIControlStateNormal];
        tile.titleLabel.font = [UIFont boldSystemFontOfSize:14.0];
        tile.tag = i;
        [tile addTarget:self action:@selector(availableWordTapped:) forControlEvents:UIControlEventTouchUpInside];
        [self.wordOrderContainer addSubview:tile];
        tileX += tW + 6.0;
    }
}

- (void)availableWordTapped:(UIButton *)sender {
    if (_isShowingResult) return;
    NSInteger idx = sender.tag;
    if (idx < 0 || idx >= (NSInteger)self.availableWords.count) return;

    NSString *word = self.availableWords[idx];
    DLExercise *ex = self.lesson.exercises[self.currentExerciseIndex];
    NSString *wTts = ex.tileTtsMap[word];
    if (wTts.length > 0) {
        [[DLDuolingoClient sharedClient] playTTSUrl:wTts orWord:nil language:nil];
    }

    [self.constructedWords addObject:word];
    [self.availableWords removeObjectAtIndex:idx];
    [self refreshWordTilesLayout];
}

- (void)constructedWordTapped:(UIButton *)sender {
    if (_isShowingResult) return;
    NSInteger idx = sender.tag;
    if (idx < 0 || idx >= (NSInteger)self.constructedWords.count) return;

    NSString *word = self.constructedWords[idx];
    [self.availableWords addObject:word];
    [self.constructedWords removeObjectAtIndex:idx];
    [self refreshWordTilesLayout];
}

- (void)actionButtonTapped {
    if (_isShowingResult) {
        self.currentExerciseIndex++;
        [self loadCurrentExercise];
        return;
    }

    DLExercise *ex = self.lesson.exercises[self.currentExerciseIndex];
    BOOL correct = NO;

    if (ex.type == DLExerciseTypeWordOrder) {
        NSString *builtSentence = [self.constructedWords componentsJoinedByString:@" "];
        correct = [ex isAnswerCorrect:builtSentence];
    } else {
        if (self.selectedOptionIndex >= 0 && self.selectedOptionIndex < (NSInteger)ex.options.count) {
            NSString *chosen = ex.options[self.selectedOptionIndex];
            correct = [ex isAnswerCorrect:chosen];
        }
    }

    _lastAnswerWasCorrect = correct;
    _isShowingResult = YES;

    if (correct) {
        self.resultTray.backgroundColor = [UIColor colorWithRed:0.85 green:0.96 blue:0.82 alpha:1.0];
        self.resultStatusLabel.text = DLLocalized(@"correct_msg");
        self.resultStatusLabel.textColor = [UIColor colorWithRed:0.2 green:0.6 blue:0.0 alpha:1.0];
        self.resultDetailLabel.text = ex.hint.length > 0 ? ex.hint : ex.correctAnswer;
        self.resultDetailLabel.textColor = [UIColor colorWithRed:0.2 green:0.5 blue:0.0 alpha:1.0];

        [self.actionButton setTitle:DLLocalized(@"continue_btn") forState:UIControlStateNormal];
        [DLIcons styleAquaButton:self.actionButton baseColor:[UIColor colorWithRed:0.25 green:0.68 blue:0.15 alpha:1.0]];

        if ([DLUserProgress sharedProgress].soundEnabled) {
            AudioServicesPlaySystemSound(1001);
        }
    } else {
        self.resultTray.backgroundColor = [UIColor colorWithRed:0.98 green:0.85 blue:0.85 alpha:1.0];
        self.resultStatusLabel.text = DLLocalized(@"correct_solution");
        self.resultStatusLabel.textColor = [UIColor colorWithRed:0.85 green:0.15 blue:0.15 alpha:1.0];
        self.resultDetailLabel.text = ex.correctAnswer;
        self.resultDetailLabel.textColor = [UIColor colorWithRed:0.75 green:0.15 blue:0.15 alpha:1.0];

        [[DLUserProgress sharedProgress] useHeart];
        [self updateHeartsDisplay];

        [self.actionButton setTitle:DLLocalized(@"got_it_btn") forState:UIControlStateNormal];
        [DLIcons styleAquaButton:self.actionButton baseColor:[UIColor colorWithRed:0.80 green:0.18 blue:0.18 alpha:1.0]];

        if ([DLUserProgress sharedProgress].soundEnabled) {
            AudioServicesPlaySystemSound(1073);
        }
    }

    [self showResultTrayAnimated:YES];
}

- (void)showResultTrayAnimated:(BOOL)animated {
    CGFloat trayHeight = 100.0;
    CGRect frame = CGRectMake(0, self.view.bounds.size.height - trayHeight - 60, self.view.bounds.size.width, trayHeight);

    void (^block)(void) = ^{
        self.resultTray.frame = frame;
    };

    if (animated) {
        [UIView animateWithDuration:0.25 animations:block];
    } else {
        block();
    }
}

- (void)hideResultTrayAnimated:(BOOL)animated {
    CGFloat trayHeight = 100.0;
    CGRect frame = CGRectMake(0, self.view.bounds.size.height, self.view.bounds.size.width, trayHeight);

    void (^block)(void) = ^{
        self.resultTray.frame = frame;
    };

    if (animated) {
        [UIView animateWithDuration:0.2 animations:block];
    } else {
        block();
    }
}

- (void)showLessonCompleteScreen {
    [self.progressBar setProgress:1.0 animated:YES];

    [[DLUserProgress sharedProgress] completeLesson:self.lesson.lessonId skillId:self.skill.skillId earnedXP:15];

    UIView *victoryView = [[UIView alloc] initWithFrame:self.view.bounds];
    victoryView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    victoryView.backgroundColor = [UIColor whiteColor];

    UIImageView *mascotIv = [[UIImageView alloc] initWithImage:[DLIcons mascotIcon:CGSizeMake(72, 72)]];
    mascotIv.frame = CGRectMake((self.view.bounds.size.width - 72) / 2.0, 42, 72, 72);
    mascotIv.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin;
    [victoryView addSubview:mascotIv];

    UILabel *titleLabel = [[UILabel alloc] initWithFrame:CGRectMake(20, 125, self.view.bounds.size.width - 40, 36)];
    titleLabel.text = @"Lekce dokončena!";
    titleLabel.font = [UIFont boldSystemFontOfSize:26.0];
    titleLabel.textColor = [UIColor colorWithRed:0.35 green:0.75 blue:0.1 alpha:1.0];
    titleLabel.textAlignment = (NSTextAlignment)1;
    [victoryView addSubview:titleLabel];

    UILabel *statsMsg = [[UILabel alloc] initWithFrame:CGRectMake(20, 170, self.view.bounds.size.width - 40, 65)];
    statsMsg.text = [NSString stringWithFormat:@"+15 XP získáno!\n+5 Drahokamů  •  %ld dní v řadě", (long)MAX(1, [DLUserProgress sharedProgress].streak)];
    statsMsg.font = [UIFont boldSystemFontOfSize:16.0];
    statsMsg.textColor = [UIColor darkGrayColor];
    statsMsg.numberOfLines = 2;
    statsMsg.textAlignment = (NSTextAlignment)1;
    [victoryView addSubview:statsMsg];

    UIButton *continueBtn = [UIButton buttonWithType:UIButtonTypeCustom];
    continueBtn.frame = CGRectMake(20, self.view.bounds.size.height - 70, self.view.bounds.size.width - 40, 48);
    continueBtn.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleTopMargin;
    continueBtn.layer.cornerRadius = 8.0;
    continueBtn.backgroundColor = [UIColor colorWithRed:0.35 green:0.75 blue:0.1 alpha:1.0];
    [continueBtn setTitle:@"HOTOVO" forState:UIControlStateNormal];
    continueBtn.titleLabel.font = [UIFont boldSystemFontOfSize:17.0];
    [continueBtn addTarget:self action:@selector(closeTapped) forControlEvents:UIControlEventTouchUpInside];
    [victoryView addSubview:continueBtn];

    [self.view addSubview:victoryView];
}

- (void)closeTapped {
    [self dismissViewControllerAnimated:YES completion:nil];
}

@end
