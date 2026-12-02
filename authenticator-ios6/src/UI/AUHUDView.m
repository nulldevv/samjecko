#import "AUHUDView.h"
#import <QuartzCore/QuartzCore.h>
#import "AUCompatibility.h"

@interface AUHUDView ()
@property (nonatomic, copy) NSString *hudText;
@property (nonatomic, copy) NSString *detailText;
@end

@implementation AUHUDView

+ (void)showInView:(UIView *)parentView text:(NSString *)text detail:(NSString *)detail {
    if (!parentView) return;
    
    // Remove any existing HUD
    for (UIView *sub in parentView.subviews) {
        if ([sub isKindOfClass:[AUHUDView class]]) {
            [sub removeFromSuperview];
        }
    }
    
    CGFloat w = 170.0f;
    CGFloat h = 135.0f;
    CGRect frame = CGRectMake((parentView.bounds.size.width - w) / 2.0f,
                              (parentView.bounds.size.height - h) / 2.0f,
                              w, h);
    
    AUHUDView *hud = [[AUHUDView alloc] initWithFrame:frame];
    hud.hudText = text;
    hud.detailText = detail;
    hud.alpha = 0.0f;
    hud.transform = CGAffineTransformMakeScale(0.85f, 0.85f);
    
    [parentView addSubview:hud];
    
    [UIView animateWithDuration:0.18 delay:0 options:UIViewAnimationOptionCurveEaseOut animations:^{
        hud.alpha = 1.0f;
        hud.transform = CGAffineTransformIdentity;
    } completion:^(BOOL finished) {
        [UIView animateWithDuration:0.35 delay:0.7 options:UIViewAnimationOptionCurveEaseIn animations:^{
            hud.alpha = 0.0f;
            hud.transform = CGAffineTransformMakeScale(0.9f, 0.9f);
        } completion:^(BOOL fin) {
            [hud removeFromSuperview];
        }];
    }];
}

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.backgroundColor = [UIColor colorWithWhite:0.08 alpha:0.88];
        self.layer.cornerRadius = 14.0f;
        self.layer.borderWidth = 1.0f;
        self.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.2].CGColor;
        self.layer.masksToBounds = YES;
        self.userInteractionEnabled = NO;
    }
    return self;
}

- (void)drawRect:(CGRect)rect {
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    if (!ctx) return;
    
    // Draw white checkmark icon
    CGPoint center = CGPointMake(rect.size.width / 2.0f, 42.0f);
    CGContextSetStrokeColorWithColor(ctx, [UIColor whiteColor].CGColor);
    CGContextSetLineWidth(ctx, 4.0f);
    CGContextSetLineCap(ctx, kCGLineCapRound);
    CGContextSetLineJoin(ctx, kCGLineJoinRound);
    
    CGContextMoveToPoint(ctx, center.x - 18.0f, center.y - 2.0f);
    CGContextAddLineToPoint(ctx, center.x - 6.0f, center.y + 11.0f);
    CGContextAddLineToPoint(ctx, center.x + 18.0f, center.y - 13.0f);
    CGContextStrokePath(ctx);
    
    // Draw Main Text
    UIFont *mainFont = [UIFont boldSystemFontOfSize:17.0f];
    CGSize mainSize = AUStringSize(self.hudText, mainFont);
    CGRect mainRect = CGRectMake((rect.size.width - mainSize.width) / 2.0f,
                                 76.0f,
                                 mainSize.width,
                                 mainSize.height);
    
    CGContextSetFillColorWithColor(ctx, [UIColor whiteColor].CGColor);
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    [self.hudText drawInRect:mainRect withFont:mainFont];
    
    // Draw Detail Text
    if (self.detailText && self.detailText.length > 0) {
        UIFont *detFont = [UIFont systemFontOfSize:12.0f];
        CGSize detSize = AUStringSizeConstrained(self.detailText, detFont, CGSizeMake(rect.size.width - 20, 26), NSLineBreakByTruncatingTail);
        CGRect detRect = CGRectMake((rect.size.width - detSize.width) / 2.0f,
                                    100.0f,
                                    detSize.width,
                                    detSize.height);
        CGContextSetFillColorWithColor(ctx, [UIColor colorWithWhite:0.85 alpha:1.0].CGColor);
        [self.detailText drawInRect:detRect withFont:detFont lineBreakMode:NSLineBreakByTruncatingTail];
    }
#pragma clang diagnostic pop
}

@end
