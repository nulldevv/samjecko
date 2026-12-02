#import "IMIcons.h"

@implementation IMIcons

+ (UIImage *)micIcon:(CGSize)size muted:(BOOL)muted color:(UIColor *)color {
    UIGraphicsBeginImageContextWithOptions(size, NO, 0.0);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    [color setStroke];
    [color setFill];
    CGContextSetLineWidth(ctx, 2.0);
    CGContextSetLineCap(ctx, kCGLineCapRound);

    CGFloat w = size.width;
    CGFloat h = size.height;

    // Microphone capsule
    UIBezierPath *cap = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(w * 0.34, h * 0.12, w * 0.32, h * 0.44) cornerRadius:w * 0.16];
    [cap fill];

    // Stand U-arc
    UIBezierPath *arc = [UIBezierPath bezierPath];
    [arc addArcWithCenter:CGPointMake(w * 0.50, h * 0.40) radius:w * 0.26 startAngle:0 endAngle:M_PI clockwise:YES];
    arc.lineWidth = 2.0;
    [arc stroke];

    // Stem & Base
    CGContextMoveToPoint(ctx, w * 0.50, h * 0.66);
    CGContextAddLineToPoint(ctx, w * 0.50, h * 0.84);
    CGContextMoveToPoint(ctx, w * 0.32, h * 0.84);
    CGContextAddLineToPoint(ctx, w * 0.68, h * 0.84);
    CGContextStrokePath(ctx);

    if (muted) {
        [[UIColor colorWithRed:1.0 green:0.25 blue:0.25 alpha:1.0] setStroke];
        CGContextSetLineWidth(ctx, 2.5);
        CGContextMoveToPoint(ctx, w * 0.18, h * 0.18);
        CGContextAddLineToPoint(ctx, w * 0.82, h * 0.82);
        CGContextStrokePath(ctx);
    }

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

+ (UIImage *)settingsIcon:(CGSize)size color:(UIColor *)color {
    UIGraphicsBeginImageContextWithOptions(size, NO, 0.0);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    [color setStroke];
    CGContextSetLineWidth(ctx, 2.0);
    CGContextSetLineCap(ctx, kCGLineCapRound);

    CGFloat cx = size.width * 0.5;
    CGFloat cy = size.height * 0.5;
    CGContextStrokeEllipseInRect(ctx, CGRectMake(cx - 4.5, cy - 4.5, 9, 9));
    for (int i = 0; i < 8; i++) {
        CGFloat a = i * (M_PI / 4.0);
        CGContextMoveToPoint(ctx, cx + cos(a) * 5.5, cy + sin(a) * 5.5);
        CGContextAddLineToPoint(ctx, cx + cos(a) * 8.5, cy + sin(a) * 8.5);
    }
    CGContextStrokePath(ctx);
    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

+ (UIImage *)broadcastIcon:(CGSize)size color:(UIColor *)color {
    UIGraphicsBeginImageContextWithOptions(size, NO, 0.0);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    [color setStroke];
    [color setFill];
    CGContextSetLineWidth(ctx, 1.8);
    CGContextSetLineCap(ctx, kCGLineCapRound);

    CGFloat cx = size.width * 0.5;
    CGFloat cy = size.height * 0.5;
    CGContextFillEllipseInRect(ctx, CGRectMake(cx - 2.5, cy - 2.5, 5, 5));

    for (int r = 1; r <= 2; r++) {
        CGFloat rad = r * 4.2;
        UIBezierPath *leftArc = [UIBezierPath bezierPathWithArcCenter:CGPointMake(cx, cy) radius:rad startAngle:M_PI * 0.72 endAngle:M_PI * 1.28 clockwise:YES];
        leftArc.lineWidth = 1.8;
        [leftArc stroke];

        UIBezierPath *rightArc = [UIBezierPath bezierPathWithArcCenter:CGPointMake(cx, cy) radius:rad startAngle:-M_PI * 0.28 endAngle:M_PI * 0.28 clockwise:YES];
        rightArc.lineWidth = 1.8;
        [rightArc stroke];
    }

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

@end
