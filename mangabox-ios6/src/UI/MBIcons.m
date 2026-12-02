#import "MBIcons.h"
#include <math.h>

@implementation MBIcons

+ (UIImage *)starIcon:(CGSize)size color:(UIColor *)color {
    UIGraphicsBeginImageContextWithOptions(size, NO, 0.0);
    [color setFill];

    CGFloat cx = size.width * 0.5;
    CGFloat cy = size.height * 0.5;
    CGFloat rOut = size.width * 0.45;
    CGFloat rIn = size.width * 0.20;

    UIBezierPath *star = [UIBezierPath bezierPath];
    for (int i = 0; i < 10; i++) {
        CGFloat a = -M_PI_2 + i * (M_PI / 5.0);
        CGFloat r = (i % 2 == 0) ? rOut : rIn;
        CGPoint pt = CGPointMake(cx + cos(a) * r, cy + sin(a) * r);
        if (i == 0) [star moveToPoint:pt];
        else [star addLineToPoint:pt];
    }
    [star closePath];
    [star fill];

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

+ (UIImage *)arrowIcon:(CGSize)size left:(BOOL)isLeft color:(UIColor *)color {
    UIGraphicsBeginImageContextWithOptions(size, NO, 0.0);
    [color setFill];

    CGFloat w = size.width;
    CGFloat h = size.height;
    UIBezierPath *p = [UIBezierPath bezierPath];
    if (isLeft) {
        [p moveToPoint:CGPointMake(w * 0.22, h * 0.50)];
        [p addLineToPoint:CGPointMake(w * 0.78, h * 0.16)];
        [p addLineToPoint:CGPointMake(w * 0.78, h * 0.84)];
    } else {
        [p moveToPoint:CGPointMake(w * 0.78, h * 0.50)];
        [p addLineToPoint:CGPointMake(w * 0.22, h * 0.16)];
        [p addLineToPoint:CGPointMake(w * 0.22, h * 0.84)];
    }
    [p closePath];
    [p fill];

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

@end
