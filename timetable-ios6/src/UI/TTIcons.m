#import "TTIcons.h"
#include <math.h>

static UIImage *TTDrawTabIcon(void (^draw)(CGContextRef ctx))
{
    // iOS 6 standard tab icon size is 30x30 pt (60x60 px on Retina)
    CGSize size = CGSizeMake(30, 30);
    UIGraphicsBeginImageContextWithOptions(size, NO, 0);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    [[UIColor whiteColor] setFill];
    [[UIColor whiteColor] setStroke];
    draw(ctx);
    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

@implementation TTIcons

+ (UIImage *)stopsTabIcon
{
    return TTDrawTabIcon(^(CGContextRef ctx) {
        CGRect sign = CGRectMake(6, 2, 18, 18);
        UIBezierPath *circle = [UIBezierPath bezierPathWithOvalInRect:sign];
        circle.lineWidth = 3.0;
        [circle stroke];

        UIBezierPath *pole = [UIBezierPath bezierPath];
        [pole moveToPoint:CGPointMake(15, 20)];
        [pole addLineToPoint:CGPointMake(15, 28)];
        pole.lineWidth = 3.0;
        pole.lineCapStyle = kCGLineCapRound;
        [pole stroke];

        UIBezierPath *base = [UIBezierPath bezierPath];
        [base moveToPoint:CGPointMake(11, 28)];
        [base addLineToPoint:CGPointMake(19, 28)];
        base.lineWidth = 2.5;
        base.lineCapStyle = kCGLineCapRound;
        [base stroke];

        [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(12.5, 8.5, 5, 5)] fill];
    });
}

+ (UIImage *)journeyTabIcon
{
    return TTDrawTabIcon(^(CGContextRef ctx) {
        [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(4, 20, 6, 6)] fill];
        [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(20, 4, 6, 6)] fill];

        UIBezierPath *path = [UIBezierPath bezierPath];
        [path moveToPoint:CGPointMake(7, 20)];
        [path addCurveToPoint:CGPointMake(23, 10)
                controlPoint1:CGPointMake(7, 8)
                controlPoint2:CGPointMake(15, 16)];
        path.lineWidth = 2.5;
        path.lineCapStyle = kCGLineCapRound;
        [path stroke];

        UIBezierPath *arrow = [UIBezierPath bezierPath];
        [arrow moveToPoint:CGPointMake(19, 10)];
        [arrow addLineToPoint:CGPointMake(23, 7)];
        [arrow addLineToPoint:CGPointMake(23, 13)];
        [arrow closePath];
        [arrow fill];
    });
}

+ (UIImage *)aboutTabIcon
{
    return TTDrawTabIcon(^(CGContextRef ctx) {
        CGRect r = CGRectMake(3, 3, 24, 24);
        UIBezierPath *circle = [UIBezierPath bezierPathWithOvalInRect:r];
        circle.lineWidth = 2.5;
        [circle stroke];

        [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(13, 8, 4, 4)] fill];

        UIBezierPath *body = [UIBezierPath bezierPath];
        [body moveToPoint:CGPointMake(13, 14)];
        [body addLineToPoint:CGPointMake(16, 14)];
        [body moveToPoint:CGPointMake(15, 14)];
        [body addLineToPoint:CGPointMake(15, 21)];
        [body moveToPoint:CGPointMake(13, 21)];
        [body addLineToPoint:CGPointMake(17, 21)];
        body.lineWidth = 2.2;
        body.lineCapStyle = kCGLineCapSquare;
        [body stroke];
    });
}

+ (UIImage *)starIconFilled:(BOOL)filled
{
    CGSize size = CGSizeMake(18, 18);
    UIGraphicsBeginImageContextWithOptions(size, NO, 0);
    [[UIColor whiteColor] setFill];
    [[UIColor whiteColor] setStroke];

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
    star.lineWidth = 1.6;
    if (filled) [star fill];
    else [star stroke];

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

+ (UIImage *)warningIcon
{
    CGSize size = CGSizeMake(16, 16);
    UIGraphicsBeginImageContextWithOptions(size, NO, 0);
    UIColor *col = [UIColor colorWithRed:0.88 green:0.22 blue:0.12 alpha:1.0];
    [col setFill];

    UIBezierPath *tri = [UIBezierPath bezierPath];
    [tri moveToPoint:CGPointMake(8, 1.5)];
    [tri addLineToPoint:CGPointMake(15, 14.5)];
    [tri addLineToPoint:CGPointMake(1, 14.5)];
    [tri closePath];
    [tri fill];

    [[UIColor whiteColor] setFill];
    [[UIBezierPath bezierPathWithRect:CGRectMake(7.2, 5.5, 1.6, 4.8)] fill];
    [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(7.1, 11.4, 1.8, 1.8)] fill];

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

@end
