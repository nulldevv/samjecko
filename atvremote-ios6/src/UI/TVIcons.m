#import "TVIcons.h"

static UIImage *TVDrawVector(CGSize size, UIColor *color, void (^block)(CGContextRef ctx, CGFloat w, CGFloat h)) {
    UIGraphicsBeginImageContextWithOptions(size, NO, 0.0);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    [color setFill];
    [color setStroke];
    block(ctx, size.width, size.height);
    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

@implementation TVIcons

+ (UIImage *)powerIcon:(CGSize)size color:(UIColor *)color {
    return TVDrawVector(size, color, ^(CGContextRef ctx, CGFloat w, CGFloat h) {
        CGFloat cx = w / 2.0;
        CGFloat cy = h / 2.0 + 1.0;
        CGFloat r = MIN(w, h) * 0.34;
        UIBezierPath *arc = [UIBezierPath bezierPathWithArcCenter:CGPointMake(cx, cy)
                                                           radius:r
                                                       startAngle:-M_PI * 0.3
                                                         endAngle:M_PI * 1.3
                                                        clockwise:YES];
        arc.lineWidth = 2.4;
        arc.lineCapStyle = kCGLineCapRound;
        [arc stroke];

        UIBezierPath *line = [UIBezierPath bezierPath];
        [line moveToPoint:CGPointMake(cx, cy - r - 2.0)];
        [line addLineToPoint:CGPointMake(cx, cy)];
        line.lineWidth = 2.4;
        line.lineCapStyle = kCGLineCapRound;
        [line stroke];
    });
}

+ (UIImage *)backIcon:(CGSize)size color:(UIColor *)color {
    return TVDrawVector(size, color, ^(CGContextRef ctx, CGFloat w, CGFloat h) {
        UIBezierPath *arrow = [UIBezierPath bezierPath];
        [arrow moveToPoint:CGPointMake(w * 0.45, h * 0.25)];
        [arrow addLineToPoint:CGPointMake(w * 0.22, h * 0.48)];
        [arrow addLineToPoint:CGPointMake(w * 0.45, h * 0.71)];
        arrow.lineWidth = 2.2;
        arrow.lineCapStyle = kCGLineCapRound;
        arrow.lineJoinStyle = kCGLineJoinRound;
        [arrow stroke];

        UIBezierPath *stem = [UIBezierPath bezierPath];
        [stem moveToPoint:CGPointMake(w * 0.24, h * 0.48)];
        [stem addLineToPoint:CGPointMake(w * 0.62, h * 0.48)];
        [stem addArcWithCenter:CGPointMake(w * 0.62, h * 0.62)
                        radius:h * 0.14
                    startAngle:-M_PI_2
                      endAngle:M_PI_2
                     clockwise:YES];
        [stem addLineToPoint:CGPointMake(w * 0.38, h * 0.76)];
        stem.lineWidth = 2.2;
        stem.lineCapStyle = kCGLineCapRound;
        [stem stroke];
    });
}

+ (UIImage *)homeIcon:(CGSize)size color:(UIColor *)color {
    return TVDrawVector(size, color, ^(CGContextRef ctx, CGFloat w, CGFloat h) {
        UIBezierPath *roof = [UIBezierPath bezierPath];
        [roof moveToPoint:CGPointMake(w * 0.18, h * 0.48)];
        [roof addLineToPoint:CGPointMake(w * 0.50, h * 0.20)];
        [roof addLineToPoint:CGPointMake(w * 0.82, h * 0.48)];
        roof.lineWidth = 2.2;
        roof.lineCapStyle = kCGLineCapRound;
        roof.lineJoinStyle = kCGLineJoinRound;
        [roof stroke];

        UIBezierPath *house = [UIBezierPath bezierPath];
        [house moveToPoint:CGPointMake(w * 0.28, h * 0.45)];
        [house addLineToPoint:CGPointMake(w * 0.28, h * 0.78)];
        [house addLineToPoint:CGPointMake(w * 0.72, h * 0.78)];
        [house addLineToPoint:CGPointMake(w * 0.72, h * 0.45)];
        house.lineWidth = 2.2;
        house.lineJoinStyle = kCGLineJoinRound;
        [house stroke];
    });
}

+ (UIImage *)menuIcon:(CGSize)size color:(UIColor *)color {
    return TVDrawVector(size, color, ^(CGContextRef ctx, CGFloat w, CGFloat h) {
        for (int i = 0; i < 3; i++) {
            CGFloat y = h * (0.28 + i * 0.22);
            UIBezierPath *bar = [UIBezierPath bezierPath];
            [bar moveToPoint:CGPointMake(w * 0.22, y)];
            [bar addLineToPoint:CGPointMake(w * 0.78, y)];
            bar.lineWidth = 2.4;
            bar.lineCapStyle = kCGLineCapRound;
            [bar stroke];
        }
    });
}

+ (UIImage *)arrowIcon:(TVArrowDirection)dir size:(CGSize)size color:(UIColor *)color {
    return TVDrawVector(size, color, ^(CGContextRef ctx, CGFloat w, CGFloat h) {
        UIBezierPath *p = [UIBezierPath bezierPath];
        switch (dir) {
            case TVArrowDirectionUp:
                [p moveToPoint:CGPointMake(w * 0.50, h * 0.28)];
                [p addLineToPoint:CGPointMake(w * 0.76, h * 0.68)];
                [p addLineToPoint:CGPointMake(w * 0.24, h * 0.68)];
                break;
            case TVArrowDirectionDown:
                [p moveToPoint:CGPointMake(w * 0.50, h * 0.72)];
                [p addLineToPoint:CGPointMake(w * 0.76, h * 0.32)];
                [p addLineToPoint:CGPointMake(w * 0.24, h * 0.32)];
                break;
            case TVArrowDirectionLeft:
                [p moveToPoint:CGPointMake(w * 0.28, h * 0.50)];
                [p addLineToPoint:CGPointMake(w * 0.68, h * 0.24)];
                [p addLineToPoint:CGPointMake(w * 0.68, h * 0.76)];
                break;
            case TVArrowDirectionRight:
                [p moveToPoint:CGPointMake(w * 0.72, h * 0.50)];
                [p addLineToPoint:CGPointMake(w * 0.32, h * 0.24)];
                [p addLineToPoint:CGPointMake(w * 0.32, h * 0.76)];
                break;
        }
        [p closePath];
        [p fill];
    });
}

+ (UIImage *)rewindIcon:(CGSize)size color:(UIColor *)color {
    return TVDrawVector(size, color, ^(CGContextRef ctx, CGFloat w, CGFloat h) {
        UIBezierPath *t1 = [UIBezierPath bezierPath];
        [t1 moveToPoint:CGPointMake(w * 0.18, h * 0.50)];
        [t1 addLineToPoint:CGPointMake(w * 0.48, h * 0.26)];
        [t1 addLineToPoint:CGPointMake(w * 0.48, h * 0.74)];
        [t1 closePath];
        [t1 fill];

        UIBezierPath *t2 = [UIBezierPath bezierPath];
        [t2 moveToPoint:CGPointMake(w * 0.48, h * 0.50)];
        [t2 addLineToPoint:CGPointMake(w * 0.78, h * 0.26)];
        [t2 addLineToPoint:CGPointMake(w * 0.78, h * 0.74)];
        [t2 closePath];
        [t2 fill];
    });
}

+ (UIImage *)playPauseIcon:(CGSize)size color:(UIColor *)color {
    return TVDrawVector(size, color, ^(CGContextRef ctx, CGFloat w, CGFloat h) {
        UIBezierPath *play = [UIBezierPath bezierPath];
        [play moveToPoint:CGPointMake(w * 0.20, h * 0.25)];
        [play addLineToPoint:CGPointMake(w * 0.52, h * 0.50)];
        [play addLineToPoint:CGPointMake(w * 0.20, h * 0.75)];
        [play closePath];
        [play fill];

        [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(w * 0.60, h * 0.26, w * 0.08, h * 0.48) cornerRadius:1.5] fill];
        [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(w * 0.74, h * 0.26, w * 0.08, h * 0.48) cornerRadius:1.5] fill];
    });
}

+ (UIImage *)fastForwardIcon:(CGSize)size color:(UIColor *)color {
    return TVDrawVector(size, color, ^(CGContextRef ctx, CGFloat w, CGFloat h) {
        UIBezierPath *t1 = [UIBezierPath bezierPath];
        [t1 moveToPoint:CGPointMake(w * 0.52, h * 0.50)];
        [t1 addLineToPoint:CGPointMake(w * 0.22, h * 0.26)];
        [t1 addLineToPoint:CGPointMake(w * 0.22, h * 0.74)];
        [t1 closePath];
        [t1 fill];

        UIBezierPath *t2 = [UIBezierPath bezierPath];
        [t2 moveToPoint:CGPointMake(w * 0.82, h * 0.50)];
        [t2 addLineToPoint:CGPointMake(w * 0.52, h * 0.26)];
        [t2 addLineToPoint:CGPointMake(w * 0.52, h * 0.74)];
        [t2 closePath];
        [t2 fill];
    });
}

+ (UIImage *)volumeDownIcon:(CGSize)size color:(UIColor *)color {
    return TVDrawVector(size, color, ^(CGContextRef ctx, CGFloat w, CGFloat h) {
        UIBezierPath *spk = [UIBezierPath bezierPath];
        [spk moveToPoint:CGPointMake(w * 0.22, h * 0.40)];
        [spk addLineToPoint:CGPointMake(w * 0.36, h * 0.40)];
        [spk addLineToPoint:CGPointMake(w * 0.52, h * 0.25)];
        [spk addLineToPoint:CGPointMake(w * 0.52, h * 0.75)];
        [spk addLineToPoint:CGPointMake(w * 0.36, h * 0.60)];
        [spk addLineToPoint:CGPointMake(w * 0.22, h * 0.60)];
        [spk closePath];
        [spk fill];

        UIBezierPath *minus = [UIBezierPath bezierPath];
        [minus moveToPoint:CGPointMake(w * 0.62, h * 0.50)];
        [minus addLineToPoint:CGPointMake(w * 0.80, h * 0.50)];
        minus.lineWidth = 2.2;
        minus.lineCapStyle = kCGLineCapRound;
        [minus stroke];
    });
}

+ (UIImage *)volumeMuteIcon:(CGSize)size color:(UIColor *)color {
    return TVDrawVector(size, color, ^(CGContextRef ctx, CGFloat w, CGFloat h) {
        UIBezierPath *spk = [UIBezierPath bezierPath];
        [spk moveToPoint:CGPointMake(w * 0.18, h * 0.40)];
        [spk addLineToPoint:CGPointMake(w * 0.32, h * 0.40)];
        [spk addLineToPoint:CGPointMake(w * 0.48, h * 0.25)];
        [spk addLineToPoint:CGPointMake(w * 0.48, h * 0.75)];
        [spk addLineToPoint:CGPointMake(w * 0.32, h * 0.60)];
        [spk addLineToPoint:CGPointMake(w * 0.18, h * 0.60)];
        [spk closePath];
        [spk fill];

        UIBezierPath *x = [UIBezierPath bezierPath];
        [x moveToPoint:CGPointMake(w * 0.58, h * 0.36)];
        [x addLineToPoint:CGPointMake(w * 0.78, h * 0.64)];
        [x moveToPoint:CGPointMake(w * 0.78, h * 0.36)];
        [x addLineToPoint:CGPointMake(w * 0.58, h * 0.64)];
        x.lineWidth = 2.2;
        x.lineCapStyle = kCGLineCapRound;
        [x stroke];
    });
}

+ (UIImage *)volumeUpIcon:(CGSize)size color:(UIColor *)color {
    return TVDrawVector(size, color, ^(CGContextRef ctx, CGFloat w, CGFloat h) {
        UIBezierPath *spk = [UIBezierPath bezierPath];
        [spk moveToPoint:CGPointMake(w * 0.18, h * 0.40)];
        [spk addLineToPoint:CGPointMake(w * 0.32, h * 0.40)];
        [spk addLineToPoint:CGPointMake(w * 0.48, h * 0.25)];
        [spk addLineToPoint:CGPointMake(w * 0.48, h * 0.75)];
        [spk addLineToPoint:CGPointMake(w * 0.32, h * 0.60)];
        [spk addLineToPoint:CGPointMake(w * 0.18, h * 0.60)];
        [spk closePath];
        [spk fill];

        UIBezierPath *plus = [UIBezierPath bezierPath];
        [plus moveToPoint:CGPointMake(w * 0.58, h * 0.50)];
        [plus addLineToPoint:CGPointMake(w * 0.80, h * 0.50)];
        [plus moveToPoint:CGPointMake(w * 0.69, h * 0.36)];
        [plus addLineToPoint:CGPointMake(w * 0.69, h * 0.64)];
        plus.lineWidth = 2.2;
        plus.lineCapStyle = kCGLineCapRound;
        [plus stroke];
    });
}

@end
