#import <UIKit/UIKit.h>
#import "CGDatabase.h"

@interface CGCraftingGridView : UIView

@property (nonatomic, strong) CGRecipe *recipe;

- (instancetype)initWithFrame:(CGRect)frame;

@end
