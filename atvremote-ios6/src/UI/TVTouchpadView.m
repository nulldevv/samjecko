#import "TVTouchpadView.h"
#import <QuartzCore/QuartzCore.h>

@interface TVTouchpadView () {
    CGPoint _lastPoint;
}
@end

@implementation TVTouchpadView

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.backgroundColor = [UIColor colorWithRed:0.15 green:0.16 blue:0.18 alpha:1.0];
        self.layer.cornerRadius = 10.0;
        self.layer.borderColor = [UIColor colorWithWhite:0.35 alpha:1.0].CGColor;
        self.layer.borderWidth = 1.5;
        self.layer.masksToBounds = YES;
        
        UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(handlePan:)];
        [self addGestureRecognizer:pan];
        
        UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(handleTap:)];
        [self addGestureRecognizer:tap];
    }
    return self;
}

- (void)handlePan:(UIPanGestureRecognizer *)gesture {
    if (gesture.state == UIGestureRecognizerStateBegan) {
        _lastPoint = [gesture locationInView:self];
    } else if (gesture.state == UIGestureRecognizerStateChanged) {
        CGPoint current = [gesture locationInView:self];
        CGFloat dx = current.x - _lastPoint.x;
        CGFloat dy = current.y - _lastPoint.y;
        _lastPoint = current;
        if ([self.delegate respondsToSelector:@selector(touchpadDidPanDeltaX:deltaY:)]) {
            [self.delegate touchpadDidPanDeltaX:dx deltaY:dy];
        }
    }
}

- (void)handleTap:(UITapGestureRecognizer *)gesture {
    if ([self.delegate respondsToSelector:@selector(touchpadDidTap)]) {
        [self.delegate touchpadDidTap];
    }
    // Visual flash
    self.backgroundColor = [UIColor colorWithRed:0.25 green:0.27 blue:0.32 alpha:1.0];
    [UIView animateWithDuration:0.2 animations:^{
        self.backgroundColor = [UIColor colorWithRed:0.15 green:0.16 blue:0.18 alpha:1.0];
    }];
}

- (void)drawRect:(CGRect)rect {
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    CGFloat cx = rect.size.width / 2.0;
    CGFloat cy = rect.size.height / 2.0;
    
    // Subtle crosshair
    CGContextSetStrokeColorWithColor(ctx, [UIColor colorWithWhite:0.3 alpha:0.4].CGColor);
    CGContextSetLineWidth(ctx, 1.0);
    CGContextMoveToPoint(ctx, cx - 15, cy);
    CGContextAddLineToPoint(ctx, cx + 15, cy);
    CGContextMoveToPoint(ctx, cx, cy - 15);
    CGContextAddLineToPoint(ctx, cx, cy + 15);
    CGContextStrokePath(ctx);
    
    // Label "SWIPE TO NAVIGATE / TAP TO CLICK"
    UIFont *font = [UIFont boldSystemFontOfSize:11.0];
    [[UIColor colorWithWhite:0.4 alpha:0.7] set];
    NSString *hint = @"TOUCHPAD / MOUSE";
    [hint drawAtPoint:CGPointMake(cx - 52, cy + 30) withFont:font];
}

@end
