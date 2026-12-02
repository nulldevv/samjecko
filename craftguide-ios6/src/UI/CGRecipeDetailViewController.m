#import "CGRecipeDetailViewController.h"
#import "CGCraftingGridView.h"
#import <QuartzCore/QuartzCore.h>

@implementation CGRecipeDetailViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = self.recipe.name;
    self.view.backgroundColor = [UIColor colorWithRed:0.18 green:0.18 blue:0.19 alpha:1.0];
    
    UIScrollView *scrollView = [[UIScrollView alloc] initWithFrame:self.view.bounds];
    scrollView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [self.view addSubview:scrollView];
    
    CGFloat w = self.view.bounds.size.width;
    
    // Header Label
    UILabel *titleLabel = [[UILabel alloc] initWithFrame:CGRectMake(20, 16, w - 40, 28)];
    titleLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    titleLabel.backgroundColor = [UIColor clearColor];
    titleLabel.textColor = [UIColor whiteColor];
    titleLabel.font = [UIFont boldSystemFontOfSize:22.0];
    titleLabel.text = self.recipe.name;
    [scrollView addSubview:titleLabel];
    
    UILabel *catLabel = [[UILabel alloc] initWithFrame:CGRectMake(20, 46, w - 40, 18)];
    catLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    catLabel.backgroundColor = [UIColor clearColor];
    catLabel.textColor = [UIColor colorWithRed:0.4 green:0.8 blue:0.4 alpha:1.0];
    catLabel.font = [UIFont boldSystemFontOfSize:13.0];
    catLabel.text = [NSString stringWithFormat:@"Category: %@", self.recipe.category];
    [scrollView addSubview:catLabel];
    
    // 3x3 Crafting Grid View
    CGFloat gridW = 270.0;
    CGFloat gridH = 170.0;
    CGFloat gridX = (w - gridW) / 2.0;
    CGCraftingGridView *gridView = [[CGCraftingGridView alloc] initWithFrame:CGRectMake(gridX, 80, gridW, gridH)];
    gridView.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin;
    gridView.recipe = self.recipe;
    [scrollView addSubview:gridView];
    
    // Ingredients Card
    UIView *card = [[UIView alloc] initWithFrame:CGRectMake(20, 270, w - 40, 90)];
    card.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    card.backgroundColor = [UIColor colorWithRed:0.25 green:0.25 blue:0.27 alpha:1.0];
    card.layer.cornerRadius = 6.0;
    card.layer.borderColor = [UIColor colorWithWhite:0.35 alpha:1.0].CGColor;
    card.layer.borderWidth = 1.0;
    [scrollView addSubview:card];
    
    UILabel *ingTitle = [[UILabel alloc] initWithFrame:CGRectMake(14, 10, card.bounds.size.width - 28, 20)];
    ingTitle.backgroundColor = [UIColor clearColor];
    ingTitle.textColor = [UIColor colorWithRed:0.95 green:0.85 blue:0.3 alpha:1.0];
    ingTitle.font = [UIFont boldSystemFontOfSize:14.0];
    ingTitle.text = @"Required Materials:";
    [card addSubview:ingTitle];
    
    UILabel *ingSummary = [[UILabel alloc] initWithFrame:CGRectMake(14, 34, card.bounds.size.width - 28, 44)];
    ingSummary.backgroundColor = [UIColor clearColor];
    ingSummary.textColor = [UIColor whiteColor];
    ingSummary.font = [UIFont systemFontOfSize:14.0];
    ingSummary.numberOfLines = 2;
    ingSummary.text = self.recipe.ingredientsSummary;
    [card addSubview:ingSummary];
    
    scrollView.contentSize = CGSizeMake(w, 390);
}

@end
