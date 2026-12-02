#import "IMVUMeterView.h"
#import <QuartzCore/QuartzCore.h>

@interface IMVUMeterView () {
    float _smoothedLevel;
}
@end

@implementation IMVUMeterView

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.backgroundColor = [UIColor colorWithRed:0.08 green:0.08 blue:0.09 alpha:1.0];
        self.layer.cornerRadius = 6.0;
        self.layer.masksToBounds = YES;
        self.layer.borderColor = [UIColor colorWithRed:0.25 green:0.25 blue:0.28 alpha:1.0].CGColor;
        self.layer.borderWidth = 1.5;
        _level = 0.0f;
        _peakLevel = 0.0f;
        _smoothedLevel = 0.0f;
        _isMuted = NO;
    }
    return self;
}

- (void)setLevel:(float)level {
    if (_isMuted) {
        _level = 0.0f;
        _smoothedLevel = 0.0f;
        [self setNeedsDisplay];
        return;
    }
    _level = (level < 0.0f) ? 0.0f : (level > 1.0f ? 1.0f : level);
    // Smooth decay
    if (_level > _smoothedLevel) {
        _smoothedLevel = _level;
    } else {
        _smoothedLevel = _smoothedLevel * 0.75f + _level * 0.25f;
    }
    [self setNeedsDisplay];
}

- (void)setPeakLevel:(float)peakLevel {
    _peakLevel = (peakLevel < 0.0f) ? 0.0f : (peakLevel > 1.0f ? 1.0f : peakLevel);
    [self setNeedsDisplay];
}

- (void)setIsMuted:(BOOL)isMuted {
    _isMuted = isMuted;
    [self setNeedsDisplay];
}

- (void)reset {
    _level = 0.0f;
    _peakLevel = 0.0f;
    _smoothedLevel = 0.0f;
    [self setNeedsDisplay];
}

- (void)drawRect:(CGRect)rect {
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    
    // Background gradient (inset glass look)
    CGColorSpaceRef colorSpace = CGColorSpaceCreateDeviceRGB();
    CGFloat bgColors[] = {
        0.05, 0.05, 0.06, 1.0,
        0.12, 0.12, 0.14, 1.0
    };
    CGGradientRef bgGrad = CGGradientCreateWithColorComponents(colorSpace, bgColors, NULL, 2);
    CGContextDrawLinearGradient(ctx, bgGrad, CGPointMake(0, 0), CGPointMake(0, rect.size.height), 0);
    CGGradientRelease(bgGrad);
    
    // Segment bars
    int numSegments = 24;
    CGFloat padX = 8.0;
    CGFloat padY = 8.0;
    CGFloat availW = rect.size.width - 2 * padX;
    CGFloat segGap = 3.0;
    CGFloat segW = (availW - (numSegments - 1) * segGap) / (CGFloat)numSegments;
    CGFloat segH = rect.size.height - 2 * padY - 14.0;
    
    int activeSegments = (int)(_smoothedLevel * numSegments);
    if (_isMuted) activeSegments = 0;
    
    for (int i = 0; i < numSegments; i++) {
        CGFloat x = padX + i * (segW + segGap);
        CGFloat y = padY + 14.0;
        CGRect segRect = CGRectMake(x, y, segW, segH);
        
        BOOL active = (i < activeSegments);
        UIColor *segColor;
        if (i < 16) {
            // Green range
            segColor = active ? [UIColor colorWithRed:0.1 green:0.85 blue:0.2 alpha:1.0]
                              : [UIColor colorWithRed:0.05 green:0.25 blue:0.08 alpha:0.6];
        } else if (i < 20) {
            // Yellow / Orange range
            segColor = active ? [UIColor colorWithRed:0.95 green:0.85 blue:0.1 alpha:1.0]
                              : [UIColor colorWithRed:0.3 green:0.25 blue:0.05 alpha:0.6];
        } else {
            // Red peak range
            segColor = active ? [UIColor colorWithRed:0.95 green:0.15 blue:0.1 alpha:1.0]
                              : [UIColor colorWithRed:0.35 green:0.05 blue:0.05 alpha:0.6];
        }
        
        CGContextSetFillColorWithColor(ctx, segColor.CGColor);
        CGContextFillRect(ctx, segRect);
        
        // Slight gloss on active segments
        if (active) {
            CGContextSetFillColorWithColor(ctx, [UIColor colorWithWhite:1.0 alpha:0.3].CGColor);
            CGContextFillRect(ctx, CGRectMake(x, y, segW, segH * 0.35));
        }
    }
    
    // Decibel markings
    UIFont *labelFont = [UIFont boldSystemFontOfSize:9.0];
    [[UIColor colorWithWhite:0.6 alpha:1.0] set];
    
    NSString *scaleLabels[] = {@"-40", @"-20", @"-12", @"-6", @"-3", @"0", @"+3"};
    int labelPositions[] = {0, 4, 10, 15, 18, 20, 23};
    for (int k = 0; k < 7; k++) {
        int idx = labelPositions[k];
        CGFloat x = padX + idx * (segW + segGap) - 4.0;
        [scaleLabels[k] drawAtPoint:CGPointMake(x, padY - 2.0) withFont:labelFont];
    }
    
    CGColorSpaceRelease(colorSpace);
}

@end
