#import "CWIcons.h"

static UIImage *CWDrawTabIcon(void (^draw)(CGContextRef ctx)) {
    CGSize size = CGSizeMake(30, 30);
    UIGraphicsBeginImageContextWithOptions(size, NO, 0.0);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    [[UIColor whiteColor] setFill];
    [[UIColor whiteColor] setStroke];
    draw(ctx);
    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

static UIImage *CWDrawVector(CGSize size, UIColor *color, void (^draw)(CGContextRef ctx, CGFloat w, CGFloat h)) {
    UIGraphicsBeginImageContextWithOptions(size, NO, 0.0);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    [color setFill];
    [color setStroke];
    draw(ctx, size.width, size.height);
    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

@implementation CWIcons

+ (UIImage *)discoverTabIcon {
    // Audio waveform + cloud waves
    return CWDrawTabIcon(^(CGContextRef ctx) {
        CGFloat heights[] = { 8, 16, 22, 14, 24, 18, 10, 15 };
        for (int i = 0; i < 8; i++) {
            CGFloat h = heights[i];
            CGFloat x = 3.0 + i * 3.3;
            CGFloat y = (30.0 - h) / 2.0;
            [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(x, y, 2.2, h) cornerRadius:1.1] fill];
        }
    });
}

+ (UIImage *)libraryTabIcon {
    // Beamed eighth notes
    return CWDrawTabIcon(^(CGContextRef ctx) {
        // Left note head
        [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(4, 19, 8, 6)] fill];
        // Right note head
        [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(17, 17, 8, 6)] fill];

        // Stems & top beam
        UIBezierPath *stems = [UIBezierPath bezierPath];
        [stems moveToPoint:CGPointMake(11, 22)];
        [stems addLineToPoint:CGPointMake(11, 7)];
        [stems addLineToPoint:CGPointMake(24, 5)];
        [stems addLineToPoint:CGPointMake(24, 20)];
        stems.lineWidth = 2.5;
        stems.lineCapStyle = kCGLineCapRound;
        stems.lineJoinStyle = kCGLineJoinRound;
        [stems stroke];
    });
}

+ (UIImage *)profileTabIcon {
    // User silhouette in circle
    return CWDrawTabIcon(^(CGContextRef ctx) {
        UIBezierPath *head = [UIBezierPath bezierPathWithOvalInRect:CGRectMake(10, 4, 10, 10)];
        [head fill];

        UIBezierPath *shoulders = [UIBezierPath bezierPath];
        [shoulders moveToPoint:CGPointMake(5, 26)];
        [shoulders addCurveToPoint:CGPointMake(25, 26)
                     controlPoint1:CGPointMake(5, 16)
                     controlPoint2:CGPointMake(25, 16)];
        [shoulders closePath];
        [shoulders fill];
    });
}

+ (UIImage *)playIcon:(CGSize)size color:(UIColor *)color {
    return CWDrawVector(size, color, ^(CGContextRef ctx, CGFloat w, CGFloat h) {
        UIBezierPath *p = [UIBezierPath bezierPath];
        [p moveToPoint:CGPointMake(w * 0.30, h * 0.20)];
        [p addLineToPoint:CGPointMake(w * 0.78, h * 0.50)];
        [p addLineToPoint:CGPointMake(w * 0.30, h * 0.80)];
        [p closePath];
        p.lineJoinStyle = kCGLineJoinRound;
        [p fill];
    });
}

+ (UIImage *)pauseIcon:(CGSize)size color:(UIColor *)color {
    return CWDrawVector(size, color, ^(CGContextRef ctx, CGFloat w, CGFloat h) {
        CGFloat bw = w * 0.18;
        CGFloat bh = h * 0.58;
        CGFloat y = (h - bh) / 2.0;
        [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(w * 0.25, y, bw, bh) cornerRadius:bw * 0.35] fill];
        [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(w * 0.57, y, bw, bh) cornerRadius:bw * 0.35] fill];
    });
}

+ (UIImage *)prevIcon:(CGSize)size color:(UIColor *)color {
    return CWDrawVector(size, color, ^(CGContextRef ctx, CGFloat w, CGFloat h) {
        // Left vertical bar
        [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(w * 0.18, h * 0.24, w * 0.10, h * 0.52) cornerRadius:1.5] fill];
        // First left triangle
        UIBezierPath *t1 = [UIBezierPath bezierPath];
        [t1 moveToPoint:CGPointMake(w * 0.28, h * 0.50)];
        [t1 addLineToPoint:CGPointMake(w * 0.56, h * 0.24)];
        [t1 addLineToPoint:CGPointMake(w * 0.56, h * 0.76)];
        [t1 closePath];
        [t1 fill];
        // Second left triangle
        UIBezierPath *t2 = [UIBezierPath bezierPath];
        [t2 moveToPoint:CGPointMake(w * 0.54, h * 0.50)];
        [t2 addLineToPoint:CGPointMake(w * 0.82, h * 0.24)];
        [t2 addLineToPoint:CGPointMake(w * 0.82, h * 0.76)];
        [t2 closePath];
        [t2 fill];
    });
}

+ (UIImage *)nextIcon:(CGSize)size color:(UIColor *)color {
    return CWDrawVector(size, color, ^(CGContextRef ctx, CGFloat w, CGFloat h) {
        // First right triangle
        UIBezierPath *t1 = [UIBezierPath bezierPath];
        [t1 moveToPoint:CGPointMake(w * 0.46, h * 0.50)];
        [t1 addLineToPoint:CGPointMake(w * 0.18, h * 0.24)];
        [t1 addLineToPoint:CGPointMake(w * 0.18, h * 0.76)];
        [t1 closePath];
        [t1 fill];
        // Second right triangle
        UIBezierPath *t2 = [UIBezierPath bezierPath];
        [t2 moveToPoint:CGPointMake(w * 0.72, h * 0.50)];
        [t2 addLineToPoint:CGPointMake(w * 0.44, h * 0.24)];
        [t2 addLineToPoint:CGPointMake(w * 0.44, h * 0.76)];
        [t2 closePath];
        [t2 fill];
        // Right vertical bar
        [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(w * 0.72, h * 0.24, w * 0.10, h * 0.52) cornerRadius:1.5] fill];
    });
}

+ (UIImage *)heartIconFilled:(BOOL)filled size:(CGSize)size color:(UIColor *)color {
    return CWDrawVector(size, color, ^(CGContextRef ctx, CGFloat w, CGFloat h) {
        UIBezierPath *p = [UIBezierPath bezierPath];
        [p moveToPoint:CGPointMake(w * 0.50, h * 0.82)];
        [p addCurveToPoint:CGPointMake(w * 0.12, h * 0.36)
             controlPoint1:CGPointMake(w * 0.22, h * 0.64)
             controlPoint2:CGPointMake(w * 0.12, h * 0.48)];
        [p addArcWithCenter:CGPointMake(w * 0.31, h * 0.34)
                     radius:w * 0.19
                 startAngle:M_PI
                   endAngle:0
                  clockwise:YES];
        [p addArcWithCenter:CGPointMake(w * 0.69, h * 0.34)
                     radius:w * 0.19
                 startAngle:M_PI
                   endAngle:0
                  clockwise:YES];
        [p addCurveToPoint:CGPointMake(w * 0.50, h * 0.82)
             controlPoint1:CGPointMake(w * 0.88, h * 0.48)
             controlPoint2:CGPointMake(w * 0.78, h * 0.64)];
        [p closePath];
        p.lineWidth = 2.0;
        if (filled) {
            [p fill];
        } else {
            [p stroke];
        }
    });
}

+ (UIImage *)placeholderArtwork:(CGSize)size {
    UIGraphicsBeginImageContextWithOptions(size, YES, 0.0);
    CGFloat w = size.width;
    CGFloat h = size.height;
    [[UIColor colorWithRed:1.0 green:0.35 blue:0.0 alpha:1.0] setFill];
    UIRectFill(CGRectMake(0, 0, w, h));

    [[UIColor whiteColor] setFill];
    CGFloat bars[] = { 0.25, 0.50, 0.70, 0.42, 0.65, 0.35 };
    CGFloat bw = w * 0.08;
    CGFloat gap = w * 0.045;
    CGFloat startX = (w - (6 * bw + 5 * gap)) / 2.0;
    for (int i = 0; i < 6; i++) {
        CGFloat bh = h * bars[i];
        CGFloat x = startX + i * (bw + gap);
        CGFloat y = (h - bh) / 2.0;
        [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(x, y, bw, bh) cornerRadius:bw * 0.5] fill];
    }
    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

@end
