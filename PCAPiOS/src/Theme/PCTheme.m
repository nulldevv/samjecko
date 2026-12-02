#import "PCTheme.h"
#import "PCModern.h"
#import "PCCommon.h"
#import <QuartzCore/QuartzCore.h>

@implementation PCTheme

+ (UIColor *)primaryBlue
{
    return [UIColor colorWithRed:24.0f / 255.0f green:116.0f / 255.0f blue:205.0f / 255.0f alpha:1.0f];
}

+ (UIColor *)darkNavy
{
    return [UIColor colorWithRed:18.0f / 255.0f green:52.0f / 255.0f blue:96.0f / 255.0f alpha:1.0f];
}

+ (UIColor *)bannerBackground
{
    return [UIColor colorWithRed:26.0f / 255.0f green:36.0f / 255.0f blue:52.0f / 255.0f alpha:1.0f];
}

+ (UIColor *)badgeColorForMethod:(NSString *)method
{
    NSString *m = [method uppercaseString] ?: @"GET";
    if ([m isEqualToString:@"POST"]) {
        return [UIColor colorWithRed:24.0f / 255.0f green:148.0f / 255.0f blue:68.0f / 255.0f alpha:1.0f];
    }
    if ([m isEqualToString:@"PUT"] || [m isEqualToString:@"PATCH"]) {
        return [UIColor colorWithRed:214.0f / 255.0f green:122.0f / 255.0f blue:18.0f / 255.0f alpha:1.0f];
    }
    if ([m isEqualToString:@"DELETE"]) {
        return [UIColor colorWithRed:198.0f / 255.0f green:40.0f / 255.0f blue:40.0f / 255.0f alpha:1.0f];
    }
    if ([m isEqualToString:@"CONNECT"] || [m isEqualToString:@"TLS"]) {
        return [UIColor colorWithRed:118.0f / 255.0f green:62.0f / 255.0f blue:178.0f / 255.0f alpha:1.0f];
    }
    return [UIColor colorWithRed:25.0f / 255.0f green:112.0f / 255.0f blue:200.0f / 255.0f alpha:1.0f];
}

+ (UIColor *)badgeColorForStatus:(NSInteger)status error:(NSString *)error
{
    if (error.length > 0 || status < 0) {
        return [UIColor colorWithRed:196.0f / 255.0f green:36.0f / 255.0f blue:36.0f / 255.0f alpha:1.0f];
    }
    if (status >= 200 && status < 300) {
        return [UIColor colorWithRed:28.0f / 255.0f green:142.0f / 255.0f blue:64.0f / 255.0f alpha:1.0f];
    }
    if (status >= 300 && status < 400) {
        return [UIColor colorWithRed:22.0f / 255.0f green:132.0f / 255.0f blue:168.0f / 255.0f alpha:1.0f];
    }
    if (status >= 400 && status < 500) {
        return [UIColor colorWithRed:208.0f / 255.0f green:118.0f / 255.0f blue:16.0f / 255.0f alpha:1.0f];
    }
    if (status >= 500) {
        return [UIColor colorWithRed:196.0f / 255.0f green:36.0f / 255.0f blue:36.0f / 255.0f alpha:1.0f];
    }
    return [UIColor colorWithRed:110.0f / 255.0f green:120.0f / 255.0f blue:135.0f / 255.0f alpha:1.0f];
}

+ (UIImage *)navigationBarBackgroundImage
{
    CGFloat w = 4.0f;
    CGFloat h = 44.0f;
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(w, h), YES, 0.0f);
    CGContextRef ctx = UIGraphicsGetCurrentContext();

    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGFloat components[16] = {
        0.22f, 0.36f, 0.54f, 1.0f,
        0.14f, 0.26f, 0.42f, 1.0f,
        0.10f, 0.21f, 0.36f, 1.0f,
        0.07f, 0.15f, 0.28f, 1.0f
    };
    CGFloat locations[4] = {0.0f, 0.5f, 0.5f, 1.0f};
    CGGradientRef grad = CGGradientCreateWithColorComponents(cs, components, locations, 4);
    CGContextDrawLinearGradient(ctx, grad, CGPointMake(0, 0), CGPointMake(0, h), 0);
    CGGradientRelease(grad);
    CGColorSpaceRelease(cs);

    CGContextSetRGBFillColor(ctx, 1.0f, 1.0f, 1.0f, 0.32f);
    CGContextFillRect(ctx, CGRectMake(0, 0, w, 1));

    CGContextSetRGBFillColor(ctx, 0.0f, 0.0f, 0.0f, 0.75f);
    CGContextFillRect(ctx, CGRectMake(0, h - 1, w, 1));

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return [img resizableImageWithCapInsets:UIEdgeInsetsMake(0, 1, 0, 1)];
}

+ (UIImage *)glossyButtonWithColor:(UIColor *)tint height:(CGFloat)height cornerRadius:(CGFloat)radius
{
    CGFloat w = radius * 2.0f + 8.0f;
    CGFloat h = height;
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(w, h), NO, 0.0f);
    CGContextRef ctx = UIGraphicsGetCurrentContext();

    CGRect rect = CGRectMake(0, 0, w, h);
    UIBezierPath *path = [UIBezierPath bezierPathWithRoundedRect:rect cornerRadius:radius];
    [path addClip];

    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGFloat r = 0.2f, g = 0.4f, b = 0.7f, a = 1.0f;
    if (![tint getRed:&r green:&g blue:&b alpha:&a]) {
        const CGFloat *c = CGColorGetComponents(tint.CGColor);
        if (c) { r = c[0]; g = c[1]; b = c[2]; }
    }

    CGFloat comp[8] = {
        (CGFloat)fmin(1.0, r * 1.28), (CGFloat)fmin(1.0, g * 1.28), (CGFloat)fmin(1.0, b * 1.28), 1.0f,
        (CGFloat)(r * 0.72), (CGFloat)(g * 0.72), (CGFloat)(b * 0.72), 1.0f
    };
    CGFloat loc[2] = {0.0f, 1.0f};
    CGGradientRef grad = CGGradientCreateWithColorComponents(cs, comp, loc, 2);
    CGContextDrawLinearGradient(ctx, grad, CGPointMake(0, 0), CGPointMake(0, h), 0);
    CGGradientRelease(grad);

    CGRect glossRect = CGRectMake(0, 0, w, h * 0.48f);
    CGFloat glossComp[8] = {
        1.0f, 1.0f, 1.0f, 0.42f,
        1.0f, 1.0f, 1.0f, 0.08f
    };
    CGGradientRef glossGrad = CGGradientCreateWithColorComponents(cs, glossComp, loc, 2);
    CGContextDrawLinearGradient(ctx, glossGrad, CGPointMake(0, 0), CGPointMake(0, glossRect.size.height), 0);
    CGGradientRelease(glossGrad);
    CGColorSpaceRelease(cs);

    CGContextSetStrokeColorWithColor(ctx, [UIColor colorWithWhite:0.0f alpha:0.45f].CGColor);
    CGContextSetLineWidth(ctx, 1.0f);
    CGRect strokeRect = CGRectInset(rect, 0.5f, 0.5f);
    UIBezierPath *strokePath = [UIBezierPath bezierPathWithRoundedRect:strokeRect cornerRadius:radius];
    [strokePath stroke];

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return [img stretchableImageWithLeftCapWidth:(NSInteger)(w * 0.5f)
                                    topCapHeight:(NSInteger)(h * 0.5f)];
}

+ (void)applyNavigationTheme:(UINavigationBar *)bar
{
    if (!bar) return;
    if (PCModernIOS()) {
        bar.barStyle = UIBarStyleDefault;
        PCModernStyleNavigationBar(bar);
        return;
    }
    bar.barStyle = UIBarStyleDefault;
    bar.tintColor = [UIColor colorWithRed:0.20f green:0.34f blue:0.54f alpha:1.0f];
}

+ (UIImage *)tabIconTraffic
{
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(30, 30), NO, 0.0f);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    [[UIColor whiteColor] setStroke];
    [[UIColor whiteColor] setFill];
    CGContextSetLineWidth(ctx, 2.2f);
    CGContextSetLineCap(ctx, kCGLineCapRound);
    CGContextSetLineJoin(ctx, kCGLineJoinRound);

    // Up arrow (upload/request)
    CGContextMoveToPoint(ctx, 10, 24);
    CGContextAddLineToPoint(ctx, 10, 7);
    CGContextMoveToPoint(ctx, 5, 12);
    CGContextAddLineToPoint(ctx, 10, 7);
    CGContextAddLineToPoint(ctx, 15, 12);

    // Down arrow (download/response)
    CGContextMoveToPoint(ctx, 20, 6);
    CGContextAddLineToPoint(ctx, 20, 23);
    CGContextMoveToPoint(ctx, 15, 18);
    CGContextAddLineToPoint(ctx, 20, 23);
    CGContextAddLineToPoint(ctx, 25, 18);
    CGContextStrokePath(ctx);

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

+ (UIImage *)tabIconApps
{
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(30, 30), NO, 0.0f);
    [[UIColor whiteColor] setFill];
    for (int r = 0; r < 2; r++) {
        for (int c = 0; c < 2; c++) {
            UIBezierPath *p = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(5 + c * 11, 5 + r * 11, 9, 9) cornerRadius:2.2f];
            [p fill];
        }
    }
    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

+ (UIImage *)tabIconComposer
{
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(30, 30), NO, 0.0f);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    [[UIColor whiteColor] setStroke];
    CGContextSetLineWidth(ctx, 2.2f);
    CGContextSetLineCap(ctx, kCGLineCapRound);
    CGContextSetLineJoin(ctx, kCGLineJoinRound);

    // Paper plane / send symbol
    CGContextMoveToPoint(ctx, 4, 15);
    CGContextAddLineToPoint(ctx, 25, 6);
    CGContextAddLineToPoint(ctx, 19, 25);
    CGContextAddLineToPoint(ctx, 13, 18);
    CGContextClosePath(ctx);
    CGContextStrokePath(ctx);

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

+ (UIImage *)tabIconSettings
{
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(30, 30), NO, 0.0f);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    [[UIColor whiteColor] setStroke];
    [[UIColor whiteColor] setFill];
    CGContextSetLineWidth(ctx, 2.2f);

    // Sliders icon
    for (int i = 0; i < 3; i++) {
        CGFloat y = 8.0f + i * 7.0f;
        CGContextMoveToPoint(ctx, 5, y);
        CGContextAddLineToPoint(ctx, 25, y);
        CGContextStrokePath(ctx);
        CGFloat kx = (i == 1) ? 19.0f : 11.0f;
        CGContextFillEllipseInRect(ctx, CGRectMake(kx - 3.0f, y - 3.0f, 6.0f, 6.0f));
    }

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

@end
