#import "DLFlashcardsViewController.h"
#import "DLCourseData.h"
#import "DLUserProgress.h"
#import "DLDuolingoClient.h"
#import "DLLocalization.h"
#import "DLIcons.h"
#import <QuartzCore/QuartzCore.h>

@interface DLFlashcardsViewController () <UITableViewDataSource, UITableViewDelegate, UIActionSheetDelegate>

@property (nonatomic, strong) UISegmentedControl *modeSegment;
@property (nonatomic, strong) UIView *flashcardContainer;
@property (nonatomic, strong) UITableView *guidebookTableView;

@property (nonatomic, strong) NSArray *cards;
@property (nonatomic, strong) NSArray *guidebooks;
@property (nonatomic, strong) NSArray *currentGuidebookPhrases;
@property (nonatomic, strong) NSArray *currentGuidebookTips;
@property (nonatomic, assign) NSInteger selectedUnitIndex;
@property (nonatomic, assign) NSInteger currentCardIndex;
@property (nonatomic, assign) BOOL isShowingBack;
@property (nonatomic, copy) NSString *loadedCourseId;

@property (nonatomic, strong) UILabel *progressCountLabel;
@property (nonatomic, strong) UIView *cardView;
@property (nonatomic, strong) UILabel *cardWordLabel;
@property (nonatomic, strong) UILabel *cardHintLabel;
@property (nonatomic, strong) UIButton *speakButton;
@property (nonatomic, strong) UIButton *againButton;
@property (nonatomic, strong) UIButton *gotItButton;
@property (nonatomic, strong) UIActivityIndicatorView *spinner;

@end

@implementation DLFlashcardsViewController

- (void)viewDidLoad {
    [super viewDidLoad];

    self.title = DLLocalized(@"tab_words");
    [DLIcons styleAquaNavigationBar:self.navigationController.navigationBar];
    self.view.backgroundColor = [DLIcons aquaPinstripeBackgroundColor];

    self.modeSegment = [[UISegmentedControl alloc] initWithItems:@[DLLocalized(@"flashcards_seg"), DLLocalized(@"guidebooks_seg")]];
    self.modeSegment.segmentedControlStyle = UISegmentedControlStyleBar;
    self.modeSegment.tintColor = [DLIcons aquaNavigationBarTintColor];
    self.modeSegment.selectedSegmentIndex = 0;
    [self.modeSegment addTarget:self action:@selector(modeChanged) forControlEvents:UIControlEventValueChanged];
    self.navigationItem.titleView = self.modeSegment;

    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"Unit"
                                                                              style:UIBarButtonItemStyleBordered
                                                                             target:self
                                                                             action:@selector(selectUnitTapped)];

    _currentCardIndex = 0;
    _isShowingBack = NO;
    _selectedUnitIndex = 0;

    [self setupUI];
    [self reloadCardsForce:NO];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    self.title = DLLocalized(@"tab_words");
    [self.modeSegment setTitle:DLLocalized(@"flashcards_seg") forSegmentAtIndex:0];
    [self.modeSegment setTitle:DLLocalized(@"guidebooks_seg") forSegmentAtIndex:1];
    [self.speakButton setTitle:DLLocalized(@"pronunciation") forState:UIControlStateNormal];
    [self.againButton setTitle:DLLocalized(@"review_again") forState:UIControlStateNormal];
    [self.gotItButton setTitle:DLLocalized(@"know_it") forState:UIControlStateNormal];

    NSString *cId = [DLUserProgress sharedProgress].activeCourseId;
    if (![cId isEqualToString:self.loadedCourseId]) {
        [self reloadCardsForce:NO];
    } else {
        [self displayCard];
    }
}

- (void)setupUI {
    self.flashcardContainer = [[UIView alloc] initWithFrame:self.view.bounds];
    self.flashcardContainer.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [self.view addSubview:self.flashcardContainer];

    self.progressCountLabel = [[UILabel alloc] initWithFrame:CGRectMake(20, 12, self.view.bounds.size.width - 40, 22)];
    self.progressCountLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    self.progressCountLabel.font = [UIFont boldSystemFontOfSize:14.0];
    self.progressCountLabel.textColor = [UIColor darkGrayColor];
    self.progressCountLabel.backgroundColor = [UIColor clearColor];
    self.progressCountLabel.textAlignment = (NSTextAlignment)1;
    [self.flashcardContainer addSubview:self.progressCountLabel];

    CGFloat cardW = self.view.bounds.size.width - 36;
    CGFloat cardH = 225;
    self.cardView = [[UIView alloc] initWithFrame:CGRectMake(18, 40, cardW, cardH)];
    self.cardView.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    self.cardView.backgroundColor = [UIColor whiteColor];
    self.cardView.layer.cornerRadius = 12.0;
    self.cardView.layer.borderWidth = 1.5;
    self.cardView.layer.borderColor = [UIColor colorWithWhite:0.85 alpha:1.0].CGColor;
    self.cardView.layer.shadowColor = [UIColor blackColor].CGColor;
    self.cardView.layer.shadowOffset = CGSizeMake(0, 3);
    self.cardView.layer.shadowOpacity = 0.12;
    self.cardView.layer.shadowRadius = 4.0;

    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(flipCard)];
    [self.cardView addGestureRecognizer:tap];

    self.cardWordLabel = [[UILabel alloc] initWithFrame:CGRectMake(14, 30, cardW - 28, 95)];
    self.cardWordLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    self.cardWordLabel.font = [UIFont boldSystemFontOfSize:22.0];
    self.cardWordLabel.textColor = [UIColor colorWithRed:0.2 green:0.25 blue:0.3 alpha:1.0];
    self.cardWordLabel.textAlignment = (NSTextAlignment)1;
    self.cardWordLabel.numberOfLines = 4;
    self.cardWordLabel.backgroundColor = [UIColor clearColor];
    [self.cardView addSubview:self.cardWordLabel];

    self.cardHintLabel = [[UILabel alloc] initWithFrame:CGRectMake(14, 130, cardW - 28, 24)];
    self.cardHintLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    self.cardHintLabel.font = [UIFont systemFontOfSize:13.0];
    self.cardHintLabel.textColor = [UIColor grayColor];
    self.cardHintLabel.textAlignment = (NSTextAlignment)1;
    self.cardHintLabel.backgroundColor = [UIColor clearColor];
    self.cardHintLabel.text = @"Klepni na kartu pro otočení";
    [self.cardView addSubview:self.cardHintLabel];

    self.speakButton = [UIButton buttonWithType:UIButtonTypeCustom];
    self.speakButton.frame = CGRectMake((cardW - 150) / 2.0, 168, 150, 38);
    self.speakButton.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin;
    [self.speakButton setImage:[DLIcons speakerIcon:CGSizeMake(18, 18) color:[UIColor whiteColor]] forState:UIControlStateNormal];
    [self.speakButton setTitle:DLLocalized(@"pronunciation") forState:UIControlStateNormal];
    self.speakButton.titleLabel.font = [UIFont boldSystemFontOfSize:14.0];
    [DLIcons styleAquaButton:self.speakButton baseColor:[UIColor colorWithRed:0.28 green:0.70 blue:0.08 alpha:1.0]];
    [self.speakButton addTarget:self action:@selector(speakCurrentCard) forControlEvents:UIControlEventTouchUpInside];
    [self.cardView addSubview:self.speakButton];

    [self.flashcardContainer addSubview:self.cardView];

    CGFloat btnW = (self.view.bounds.size.width - 50) / 2.0;
    CGFloat btnY = self.view.bounds.size.height - 68;

    self.againButton = [UIButton buttonWithType:UIButtonTypeCustom];
    self.againButton.frame = CGRectMake(20, btnY, btnW, 46);
    self.againButton.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleRightMargin | UIViewAutoresizingFlexibleTopMargin;
    [self.againButton setTitle:DLLocalized(@"review_again") forState:UIControlStateNormal];
    self.againButton.titleLabel.font = [UIFont boldSystemFontOfSize:16.0];
    [DLIcons styleAquaButton:self.againButton baseColor:[UIColor colorWithRed:0.86 green:0.46 blue:0.12 alpha:1.0]];
    [self.againButton addTarget:self action:@selector(againTapped) forControlEvents:UIControlEventTouchUpInside];
    [self.flashcardContainer addSubview:self.againButton];

    self.gotItButton = [UIButton buttonWithType:UIButtonTypeCustom];
    self.gotItButton.frame = CGRectMake(30 + btnW, btnY, btnW, 46);
    self.gotItButton.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleTopMargin;
    [self.gotItButton setTitle:DLLocalized(@"know_it") forState:UIControlStateNormal];
    self.gotItButton.titleLabel.font = [UIFont boldSystemFontOfSize:16.0];
    [DLIcons styleAquaButton:self.gotItButton baseColor:[UIColor colorWithRed:0.25 green:0.68 blue:0.15 alpha:1.0]];
    [self.gotItButton addTarget:self action:@selector(gotItTapped) forControlEvents:UIControlEventTouchUpInside];
    [self.flashcardContainer addSubview:self.gotItButton];

    // Guidebook TableView
    self.guidebookTableView = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStyleGrouped];
    self.guidebookTableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.guidebookTableView.backgroundColor = [UIColor clearColor];
    self.guidebookTableView.backgroundView = nil;
    self.guidebookTableView.dataSource = self;
    self.guidebookTableView.delegate = self;
    self.guidebookTableView.hidden = YES;
    [self.view addSubview:self.guidebookTableView];

    self.spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleGray];
    self.spinner.center = CGPointMake(self.view.bounds.size.width / 2.0, 150);
    self.spinner.hidesWhenStopped = YES;
    [self.view addSubview:self.spinner];
}

- (void)modeChanged {
    BOOL showGuidebook = (self.modeSegment.selectedSegmentIndex == 1);
    self.flashcardContainer.hidden = showGuidebook;
    self.guidebookTableView.hidden = !showGuidebook;
    if (showGuidebook) {
        [self.guidebookTableView reloadData];
    }
}

- (void)reloadCardsForce:(BOOL)force {
    DLUserProgress *prog = [DLUserProgress sharedProgress];
    self.loadedCourseId = prog.activeCourseId;

    [self.spinner startAnimating];
    [[DLDuolingoClient sharedClient] fetchCourseForFromLanguage:prog.activeFromLanguage ?: @"en"
                                               learningLanguage:prog.activeLearningLanguage ?: @"es"
                                                   forceRefresh:force
                                                     completion:^(DLCourse *course, NSError *error) {
        self.guidebooks = course.guidebooks ?: @[];
        if (self.guidebooks.count > 0) {
            if (self.selectedUnitIndex >= (NSInteger)self.guidebooks.count) self.selectedUnitIndex = 0;
            [self loadGuidebookAtIndex:self.selectedUnitIndex];
        } else {
            [self.spinner stopAnimating];
            self.cards = [DLCourseData flashcardsForCourse:prog.activeLearningLanguage ?: @"es"];
            self.currentGuidebookPhrases = self.cards;
            self.currentGuidebookTips = @[];
            _currentCardIndex = 0;
            _isShowingBack = NO;
            [self displayCard];
            [self.guidebookTableView reloadData];
        }
    }];
}

- (void)loadGuidebookAtIndex:(NSInteger)idx {
    if (idx < 0 || idx >= (NSInteger)self.guidebooks.count) return;
    self.selectedUnitIndex = idx;
    NSDictionary *gb = self.guidebooks[idx];
    NSString *url = gb[@"url"];
    [self.spinner startAnimating];

    [[DLDuolingoClient sharedClient] fetchGuidebookAtUrl:url completion:^(NSArray *phrases, NSArray *words, NSArray *tips, NSError *error) {
        [self.spinner stopAnimating];
        NSMutableArray *combined = [NSMutableArray array];
        if (words.count > 0) [combined addObjectsFromArray:words];
        if (phrases.count > 0) [combined addObjectsFromArray:phrases];
        if (combined.count == 0) {
            combined = [[DLCourseData flashcardsForCourse:[DLUserProgress sharedProgress].activeLearningLanguage ?: @"es"] mutableCopy];
        }
        self.cards = combined;
        self.currentGuidebookPhrases = phrases.count > 0 ? phrases : combined;
        self.currentGuidebookTips = tips ?: @[];
        _currentCardIndex = 0;
        _isShowingBack = NO;
        [self displayCard];
        [self.guidebookTableView reloadData];
    }];
}

- (void)selectUnitTapped {
    if (self.guidebooks.count == 0) {
        [self reloadCardsForce:YES];
        return;
    }
    UIActionSheet *sheet = [[UIActionSheet alloc] initWithTitle:@"Vyber lekci (Guidebook)"
                                                       delegate:self
                                              cancelButtonTitle:nil
                                         destructiveButtonTitle:nil
                                              otherButtonTitles:nil];
    NSInteger count = MIN((NSInteger)self.guidebooks.count, 12);
    for (NSInteger i = 0; i < count; i++) {
        NSDictionary *gb = self.guidebooks[i];
        [sheet addButtonWithTitle:[NSString stringWithFormat:@"Unit %ld: %@", (long)(i + 1), gb[@"title"] ?: @"Guidebook"]];
    }
    sheet.cancelButtonIndex = [sheet addButtonWithTitle:@"Zrušit"];
    [sheet showFromTabBar:self.tabBarController.tabBar];
}

- (void)actionSheet:(UIActionSheet *)actionSheet clickedButtonAtIndex:(NSInteger)buttonIndex {
    if (buttonIndex == actionSheet.cancelButtonIndex) return;
    if (buttonIndex >= 0 && buttonIndex < (NSInteger)self.guidebooks.count) {
        [self loadGuidebookAtIndex:buttonIndex];
    }
}

- (void)displayCard {
    if (self.cards.count == 0) {
        self.progressCountLabel.text = @"Načítám slovíčka...";
        self.cardWordLabel.text = @"...";
        return;
    }
    if (_currentCardIndex >= (NSInteger)self.cards.count) _currentCardIndex = 0;

    NSDictionary *card = self.cards[_currentCardIndex];
    NSString *unitTitle = (self.guidebooks.count > self.selectedUnitIndex) ? self.guidebooks[self.selectedUnitIndex][@"title"] : @"Slovíčka";
    self.progressCountLabel.text = [NSString stringWithFormat:@"%@ • Karta %ld z %lu", unitTitle, (long)(_currentCardIndex + 1), (unsigned long)self.cards.count];

    if (_isShowingBack) {
        self.cardWordLabel.text = card[@"back"];
        self.cardWordLabel.textColor = [UIColor colorWithRed:0.1 green:0.5 blue:0.8 alpha:1.0];
        self.cardHintLabel.text = [NSString stringWithFormat:@"Originál: %@", card[@"front"]];
    } else {
        self.cardWordLabel.text = card[@"front"];
        self.cardWordLabel.textColor = [UIColor colorWithRed:0.2 green:0.25 blue:0.3 alpha:1.0];
        self.cardHintLabel.text = @"Klepni na kartu pro překlad";
    }
}

- (void)speakCurrentCard {
    if (self.cards.count == 0 || _currentCardIndex >= (NSInteger)self.cards.count) return;
    NSDictionary *card = self.cards[_currentCardIndex];
    NSString *tts = card[@"tts"];
    NSString *word = card[@"front"];
    NSString *lang = [DLUserProgress sharedProgress].activeLearningLanguage ?: @"es";
    [[DLDuolingoClient sharedClient] playTTSUrl:tts orWord:word language:lang];
}

- (void)flipCard {
    [UIView transitionWithView:self.cardView
                      duration:0.3
                       options:UIViewAnimationOptionTransitionFlipFromRight
                    animations:^{
                        self.isShowingBack = !self.isShowingBack;
                        [self displayCard];
                    }
                    completion:^(BOOL finished) {
                        if (self.isShowingBack) {
                            [self speakCurrentCard];
                        }
                    }];
}

- (void)gotItTapped {
    if (self.cards.count == 0) return;
    _currentCardIndex = (_currentCardIndex + 1) % self.cards.count;
    _isShowingBack = NO;
    [[DLUserProgress sharedProgress] completeLesson:nil skillId:nil earnedXP:2];
    [self displayCard];
    [self speakCurrentCard];
}

- (void)againTapped {
    if (self.cards.count == 0) return;
    _currentCardIndex = (_currentCardIndex + 1) % self.cards.count;
    _isShowingBack = NO;
    [self displayCard];
    [self speakCurrentCard];
}

#pragma mark - Guidebook TableView

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return self.currentGuidebookTips.count > 0 ? 2 : 1;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    if (section == 0) {
        NSString *uTitle = (self.guidebooks.count > self.selectedUnitIndex) ? self.guidebooks[self.selectedUnitIndex][@"title"] : @"Lekce";
        return [NSString stringWithFormat:@"Klíčové fráze: %@ (klepni pro poslech)", uTitle];
    }
    return @"Gramatické tipy a poznámky";
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (section == 0) return self.currentGuidebookPhrases.count;
    return self.currentGuidebookTips.count;
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath {
    if (indexPath.section == 0) return 60.0;
    NSString *tip = self.currentGuidebookTips[indexPath.row];
    CGSize sz = [tip sizeWithFont:[UIFont systemFontOfSize:14.0] constrainedToSize:CGSizeMake(tableView.bounds.size.width - 40, 400) lineBreakMode:NSLineBreakByWordWrapping];
    return MAX(48.0, sz.height + 24.0);
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    if (indexPath.section == 0) {
        static NSString *PId = @"PhraseCell";
        UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:PId];
        if (!cell) {
            cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:PId];
            cell.textLabel.font = [UIFont boldSystemFontOfSize:15.0];
            cell.detailTextLabel.font = [UIFont systemFontOfSize:13.0];
            cell.detailTextLabel.textColor = [UIColor darkGrayColor];
            cell.imageView.image = [DLIcons speakerIcon:CGSizeMake(20, 20) color:[UIColor colorWithRed:0.11 green:0.69 blue:0.96 alpha:1.0]];
        }
        NSDictionary *ph = self.currentGuidebookPhrases[indexPath.row];
        cell.textLabel.text = ph[@"front"] ?: @"";
        cell.detailTextLabel.text = ph[@"back"] ?: @"";
        return cell;
    } else {
        static NSString *TId = @"TipCell";
        UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:TId];
        if (!cell) {
            cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:TId];
            cell.textLabel.font = [UIFont systemFontOfSize:14.0];
            cell.textLabel.numberOfLines = 0;
            cell.selectionStyle = UITableViewCellSelectionStyleNone;
        }
        cell.textLabel.text = self.currentGuidebookTips[indexPath.row];
        return cell;
    }
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.section == 0 && indexPath.row < (NSInteger)self.currentGuidebookPhrases.count) {
        NSDictionary *ph = self.currentGuidebookPhrases[indexPath.row];
        NSString *lang = [DLUserProgress sharedProgress].activeLearningLanguage ?: @"es";
        [[DLDuolingoClient sharedClient] playTTSUrl:ph[@"tts"] orWord:ph[@"front"] language:lang];
    }
}

@end
