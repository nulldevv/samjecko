#import "CGCraftingGridView.h"
#import <QuartzCore/QuartzCore.h>

@interface CGCraftingGridView () {
    UILabel *_slotLabels[9];
    UILabel *_outputLabel;
    UILabel *_countBadge;
}
@end

@implementation CGCraftingGridView

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.backgroundColor = [UIColor colorWithRed:0.77 green:0.77 blue:0.77 alpha:1.0]; // Minecraft GUI gray
        self.layer.borderColor = [UIColor colorWithRed:0.22 green:0.22 blue:0.22 alpha:1.0].CGColor;
        self.layer.borderWidth = 3.0;
        self.layer.cornerRadius = 4.0;
        self.layer.shadowColor = [UIColor blackColor].CGColor;
        self.layer.shadowOpacity = 0.35;
        self.layer.shadowOffset = CGSizeMake(0, 3);
        self.layer.shadowRadius = 4.0;
        
        [self setupSlots];
    }
    return self;
}

- (void)setupSlots {
    CGFloat slotSize = 44.0;
    CGFloat startX = 14.0;
    CGFloat startY = 14.0;
    CGFloat gap = 4.0;
    
    // 3x3 Grid
    for (int row = 0; row < 3; row++) {
        for (int col = 0; col < 3; col++) {
            int idx = row * 3 + col;
            CGFloat x = startX + col * (slotSize + gap);
            CGFloat y = startY + row * (slotSize + gap);
            
            UIView *slotBg = [[UIView alloc] initWithFrame:CGRectMake(x, y, slotSize, slotSize)];
            slotBg.backgroundColor = [UIColor colorWithRed:0.55 green:0.55 blue:0.55 alpha:1.0];
            slotBg.layer.borderColor = [UIColor colorWithRed:0.25 green:0.25 blue:0.25 alpha:1.0].CGColor;
            slotBg.layer.borderWidth = 2.0;
            [self addSubview:slotBg];
            
            UILabel *lbl = [[UILabel alloc] initWithFrame:slotBg.bounds];
            lbl.backgroundColor = [UIColor clearColor];
            lbl.textColor = [UIColor whiteColor];
            lbl.font = [UIFont boldSystemFontOfSize:9.0];
            lbl.textAlignment = (NSTextAlignment)1; // Center
            lbl.numberOfLines = 2;
            [slotBg addSubview:lbl];
            _slotLabels[idx] = lbl;
        }
    }
    
    // Output Slot (Larger, on the right side)
    CGFloat outX = startX + 3 * (slotSize + gap) + 38.0;
    CGFloat outY = startY + (slotSize + gap);
    CGFloat outSize = 52.0;
    
    UIView *outBg = [[UIView alloc] initWithFrame:CGRectMake(outX, outY, outSize, outSize)];
    outBg.backgroundColor = [UIColor colorWithRed:0.55 green:0.55 blue:0.55 alpha:1.0];
    outBg.layer.borderColor = [UIColor colorWithRed:0.25 green:0.25 blue:0.25 alpha:1.0].CGColor;
    outBg.layer.borderWidth = 2.5;
    [self addSubview:outBg];
    
    _outputLabel = [[UILabel alloc] initWithFrame:outBg.bounds];
    _outputLabel.backgroundColor = [UIColor clearColor];
    _outputLabel.textColor = [UIColor colorWithRed:0.95 green:0.95 blue:0.2 alpha:1.0]; // Gold/yellow Minecraft text
    _outputLabel.font = [UIFont boldSystemFontOfSize:10.0];
    _outputLabel.textAlignment = (NSTextAlignment)1;
    _outputLabel.numberOfLines = 2;
    [outBg addSubview:_outputLabel];
    
    _countBadge = [[UILabel alloc] initWithFrame:CGRectMake(outSize - 20, outSize - 16, 18, 14)];
    _countBadge.backgroundColor = [UIColor colorWithWhite:0.1 alpha:0.8];
    _countBadge.textColor = [UIColor whiteColor];
    _countBadge.font = [UIFont boldSystemFontOfSize:10.0];
    _countBadge.textAlignment = (NSTextAlignment)1;
    _countBadge.layer.cornerRadius = 3.0;
    _countBadge.layer.masksToBounds = YES;
    [outBg addSubview:_countBadge];
}

- (void)setRecipe:(CGRecipe *)recipe {
    _recipe = recipe;
    
    for (int i = 0; i < 9; i++) {
        NSString *item = (recipe.grid && i < recipe.grid.count) ? recipe.grid[i] : @"";
        _slotLabels[i].text = item;
    }
    
    _outputLabel.text = recipe.outputItem ?: @"";
    if (recipe.outputCount > 1) {
        _countBadge.text = [NSString stringWithFormat:@"%ld", (long)recipe.outputCount];
        _countBadge.hidden = NO;
    } else {
        _countBadge.hidden = YES;
    }
    
    [self setNeedsDisplay];
}

- (void)drawRect:(CGRect)rect {
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    
    // Draw arrow between grid and output slot
    CGFloat arrowX = 14.0 + 3 * (44.0 + 4.0) + 8.0;
    CGFloat arrowY = 14.0 + (44.0 + 4.0) + 18.0;
    
    CGContextSetStrokeColorWithColor(ctx, [UIColor colorWithRed:0.35 green:0.35 blue:0.35 alpha:1.0].CGColor);
    CGContextSetLineWidth(ctx, 4.0);
    CGContextMoveToPoint(ctx, arrowX, arrowY);
    CGContextAddLineToPoint(ctx, arrowX + 16.0, arrowY);
    CGContextStrokePath(ctx);
    
    // Arrow head
    CGContextSetFillColorWithColor(ctx, [UIColor colorWithRed:0.35 green:0.35 blue:0.35 alpha:1.0].CGColor);
    CGContextMoveToPoint(ctx, arrowX + 16.0, arrowY - 8.0);
    CGContextAddLineToPoint(ctx, arrowX + 26.0, arrowY);
    CGContextAddLineToPoint(ctx, arrowX + 16.0, arrowY + 8.0);
    CGContextClosePath(ctx);
    CGContextFillPath(ctx);
}

@end
