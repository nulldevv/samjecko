#import "AUProgressRingView.h"
#import "AUTheme.h"
#import "AUCompatibility.h"

@implementation AUProgressRingView

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.backgroundColor = [UIColor clearColor];
        self.userInteractionEnabled = NO;
        _progress = 1.0f;
        _remainingSeconds = 30;
        _showSecondsText = YES;
        _ringWidth = 3.5f;
    }
    return self;
}

- (void)setProgress:(CGFloat)progress remainingSeconds:(NSUInteger)seconds animated:(BOOL)animated {
    _progress = MAX(0.0f, MIN(1.0f, progress));
    _remainingSeconds = seconds;
    [self setNeedsDisplay];
}

- (void)drawRect:(CGRect)rect {
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    if (!ctx) return;
    
    CGPoint center = CGPointMake(CGRectGetMidX(rect), CGRectGetMidY(rect));
    CGFloat radius = (MIN(rect.size.width, rect.size.height) - _ringWidth - 2.0f) / 2.0f;
    if (radius <= 0) return;
    
    // Background Track Ring
    CGContextSetStrokeColorWithColor(ctx, [UIColor colorWithWhite:0.75 alpha:0.35].CGColor);
    CGContextSetLineWidth(ctx, _ringWidth);
    CGContextAddArc(ctx, center.x, center.y, radius, 0, (CGFloat)(2 * M_PI), 0);
    CGContextStrokePath(ctx);
    
    // Determine color based on remaining seconds
    UIColor *ringColor;
    if (_remainingSeconds > 10) {
        ringColor = [[AUTheme sharedTheme] ringNormalColor];
    } else if (_remainingSeconds > 5) {
        ringColor = [[AUTheme sharedTheme] ringWarningColor];
    } else {
        ringColor = [[AUTheme sharedTheme] ringUrgentColor];
    }
    
    // Active Progress Arc
    if (_progress > 0.001f) {
        CGFloat startAngle = (CGFloat)(-M_PI_2);
        CGFloat endAngle = startAngle + (CGFloat)(2 * M_PI * _progress);
        
        CGContextSetStrokeColorWithColor(ctx, ringColor.CGColor);
        CGContextSetLineWidth(ctx, _ringWidth);
        CGContextSetLineCap(ctx, kCGLineCapRound);
        CGContextAddArc(ctx, center.x, center.y, radius, startAngle, endAngle, 0);
        CGContextStrokePath(ctx);
    }
    
    // Centered Seconds Text
    if (_showSecondsText && rect.size.width >= 24) {
        NSString *secStr = [NSString stringWithFormat:@"%lu", (unsigned long)_remainingSeconds];
        UIFont *font = [UIFont boldSystemFontOfSize:rect.size.width > 36 ? 12.0f : 10.0f];
        
        CGSize strSize = AUStringSize(secStr, font);
        CGRect textRect = CGRectMake(center.x - strSize.width / 2.0f,
                                     center.y - strSize.height / 2.0f,
                                     strSize.width,
                                     strSize.height);
        
        // Shadow for retro depth
        BOOL isDark = [AUTheme sharedTheme].isDark;
        UIColor *shadowColor = isDark ? [UIColor colorWithWhite:0.0 alpha:0.8] : [UIColor colorWithWhite:1.0 alpha:0.7];
        CGContextSetFillColorWithColor(ctx, shadowColor.CGColor);
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
        CGFloat shadowOffsetY = isDark ? -1.0f : 1.0f;
        [secStr drawInRect:CGRectOffset(textRect, 0, shadowOffsetY) withFont:font];
        
        CGContextSetFillColorWithColor(ctx, ringColor.CGColor);
        [secStr drawInRect:textRect withFont:font];
#pragma clang diagnostic pop
    }
}

@end
