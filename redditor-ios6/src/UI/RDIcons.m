#import "RDIcons.h"
#include <math.h>

@implementation RDIcons

+ (UIImage *)tabListIcon {
    CGSize size = CGSizeMake(30, 30);
    UIGraphicsBeginImageContextWithOptions(size, NO, 0.0);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    [[UIColor whiteColor] setFill];
    [[UIColor whiteColor] setStroke];
    CGContextSetLineWidth(ctx, 2.4);
    CGContextSetLineCap(ctx, kCGLineCapRound);

    for (int i = 0; i < 3; i++) {
        CGFloat y = 8.0 + i * 7.0;
        CGContextFillEllipseInRect(ctx, CGRectMake(4.0, y - 2.0, 4.0, 4.0));
        CGContextMoveToPoint(ctx, 11.5, y);
        CGContextAddLineToPoint(ctx, 25.5, y);
    }
    CGContextStrokePath(ctx);

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

+ (UIImage *)tabFeedIcon {
    CGSize size = CGSizeMake(30, 30);
    UIGraphicsBeginImageContextWithOptions(size, NO, 0.0);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    [[UIColor whiteColor] setStroke];
    [[UIColor whiteColor] setFill];
    CGContextSetLineWidth(ctx, 2.0);

    UIBezierPath *card = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(4, 5, 22, 20) cornerRadius:3.5];
    card.lineWidth = 2.0;
    [card stroke];

    CGContextFillRect(ctx, CGRectMake(7.5, 9, 15, 3));
    CGContextFillRect(ctx, CGRectMake(7.5, 14.5, 15, 2));
    CGContextFillRect(ctx, CGRectMake(7.5, 18.5, 10, 2));

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

+ (UIImage *)tabAccountIcon {
    CGSize size = CGSizeMake(30, 30);
    UIGraphicsBeginImageContextWithOptions(size, NO, 0.0);
    [[UIColor whiteColor] setFill];

    [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(10, 4, 10, 10)] fill];
    UIBezierPath *body = [UIBezierPath bezierPath];
    [body moveToPoint:CGPointMake(5, 26)];
    [body addQuadCurveToPoint:CGPointMake(25, 26) controlPoint:CGPointMake(15, 14)];
    [body closePath];
    [body fill];

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

+ (UIImage *)upvoteIcon:(CGSize)size active:(BOOL)active {
    UIGraphicsBeginImageContextWithOptions(size, NO, 0.0);
    UIColor *col = active ? [UIColor colorWithRed:1.0 green:0.42 blue:0.10 alpha:1.0] : [UIColor darkGrayColor];
    [col setFill];

    CGFloat w = size.width;
    CGFloat h = size.height;
    UIBezierPath *p = [UIBezierPath bezierPath];
    [p moveToPoint:CGPointMake(w * 0.50, h * 0.14)];
    [p addLineToPoint:CGPointMake(w * 0.86, h * 0.54)];
    [p addLineToPoint:CGPointMake(w * 0.64, h * 0.54)];
    [p addLineToPoint:CGPointMake(w * 0.64, h * 0.86)];
    [p addLineToPoint:CGPointMake(w * 0.36, h * 0.86)];
    [p addLineToPoint:CGPointMake(w * 0.36, h * 0.54)];
    [p addLineToPoint:CGPointMake(w * 0.14, h * 0.54)];
    [p closePath];
    [p fill];

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

+ (UIImage *)downvoteIcon:(CGSize)size active:(BOOL)active {
    UIGraphicsBeginImageContextWithOptions(size, NO, 0.0);
    UIColor *col = active ? [UIColor colorWithRed:0.35 green:0.48 blue:0.92 alpha:1.0] : [UIColor darkGrayColor];
    [col setFill];

    CGFloat w = size.width;
    CGFloat h = size.height;
    UIBezierPath *p = [UIBezierPath bezierPath];
    [p moveToPoint:CGPointMake(w * 0.50, h * 0.86)];
    [p addLineToPoint:CGPointMake(w * 0.86, h * 0.46)];
    [p addLineToPoint:CGPointMake(w * 0.64, h * 0.46)];
    [p addLineToPoint:CGPointMake(w * 0.64, h * 0.14)];
    [p addLineToPoint:CGPointMake(w * 0.36, h * 0.14)];
    [p addLineToPoint:CGPointMake(w * 0.36, h * 0.46)];
    [p addLineToPoint:CGPointMake(w * 0.14, h * 0.46)];
    [p closePath];
    [p fill];

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

+ (UIImage *)starIcon:(CGSize)size saved:(BOOL)saved {
    UIGraphicsBeginImageContextWithOptions(size, NO, 0.0);
    UIColor *col = saved ? [UIColor colorWithRed:0.92 green:0.68 blue:0.05 alpha:1.0] : [UIColor darkGrayColor];
    [col setFill];
    [col setStroke];

    CGFloat cx = size.width * 0.5;
    CGFloat cy = size.height * 0.5;
    CGFloat rOut = size.width * 0.44;
    CGFloat rIn = size.width * 0.19;

    UIBezierPath *star = [UIBezierPath bezierPath];
    for (int i = 0; i < 10; i++) {
        CGFloat a = -M_PI_2 + i * (M_PI / 5.0);
        CGFloat r = (i % 2 == 0) ? rOut : rIn;
        CGPoint pt = CGPointMake(cx + cos(a) * r, cy + sin(a) * r);
        if (i == 0) [star moveToPoint:pt];
        else [star addLineToPoint:pt];
    }
    [star closePath];
    star.lineWidth = 1.5;
    if (saved) [star fill];
    else [star stroke];

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

@end
