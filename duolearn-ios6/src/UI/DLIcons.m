#import "DLIcons.h"
#import <QuartzCore/QuartzCore.h>

static UIImage *DLDrawTabIcon(void (^draw)(CGContextRef ctx)) {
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

static UIImage *DLDrawImage(CGSize size, void (^draw)(CGContextRef ctx, CGFloat w, CGFloat h)) {
    UIGraphicsBeginImageContextWithOptions(size, NO, 0.0);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    draw(ctx, size.width, size.height);
    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

@implementation DLIcons

+ (UIImage *)coursesTabIcon {
    // Graduation cap / skill tree
    return DLDrawTabIcon(^(CGContextRef ctx) {
        UIBezierPath *cap = [UIBezierPath bezierPath];
        [cap moveToPoint:CGPointMake(15, 4)];
        [cap addLineToPoint:CGPointMake(28, 11)];
        [cap addLineToPoint:CGPointMake(15, 18)];
        [cap addLineToPoint:CGPointMake(2, 11)];
        [cap closePath];
        [cap fill];

        UIBezierPath *base = [UIBezierPath bezierPath];
        [base moveToPoint:CGPointMake(7, 15)];
        [base addLineToPoint:CGPointMake(7, 22)];
        [base addCurveToPoint:CGPointMake(23, 22)
                controlPoint1:CGPointMake(11, 26)
                controlPoint2:CGPointMake(19, 26)];
        [base addLineToPoint:CGPointMake(23, 15)];
        base.lineWidth = 2.4;
        base.lineCapStyle = kCGLineCapRound;
        [base stroke];

        UIBezierPath *tassel = [UIBezierPath bezierPath];
        [tassel moveToPoint:CGPointMake(26, 12)];
        [tassel addLineToPoint:CGPointMake(26, 22)];
        tassel.lineWidth = 2.0;
        tassel.lineCapStyle = kCGLineCapRound;
        [tassel stroke];
    });
}

+ (UIImage *)wordsTabIcon {
    // Open vocabulary book / cards
    return DLDrawTabIcon(^(CGContextRef ctx) {
        UIBezierPath *leftPage = [UIBezierPath bezierPath];
        [leftPage moveToPoint:CGPointMake(15, 7)];
        [leftPage addCurveToPoint:CGPointMake(3, 6) controlPoint1:CGPointMake(11, 5) controlPoint2:CGPointMake(7, 5)];
        [leftPage addLineToPoint:CGPointMake(3, 23)];
        [leftPage addCurveToPoint:CGPointMake(15, 25) controlPoint1:CGPointMake(7, 23) controlPoint2:CGPointMake(11, 23)];
        [leftPage closePath];
        leftPage.lineWidth = 2.3;
        [leftPage stroke];

        UIBezierPath *rightPage = [UIBezierPath bezierPath];
        [rightPage moveToPoint:CGPointMake(15, 7)];
        [rightPage addCurveToPoint:CGPointMake(27, 6) controlPoint1:CGPointMake(19, 5) controlPoint2:CGPointMake(23, 5)];
        [rightPage addLineToPoint:CGPointMake(27, 23)];
        [rightPage addCurveToPoint:CGPointMake(15, 25) controlPoint1:CGPointMake(23, 23) controlPoint2:CGPointMake(19, 23)];
        [rightPage closePath];
        rightPage.lineWidth = 2.3;
        [rightPage stroke];
    });
}

+ (UIImage *)profileTabIcon {
    // Trophy / shield badge
    return DLDrawTabIcon(^(CGContextRef ctx) {
        [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(10, 4, 10, 10)] fill];
        UIBezierPath *body = [UIBezierPath bezierPath];
        [body moveToPoint:CGPointMake(5, 26)];
        [body addCurveToPoint:CGPointMake(25, 26)
                controlPoint1:CGPointMake(5, 16)
                controlPoint2:CGPointMake(25, 16)];
        [body closePath];
        [body fill];
    });
}

+ (UIImage *)settingsTabIcon {
    // Sliders / tuning controls
    return DLDrawTabIcon(^(CGContextRef ctx) {
        CGFloat ys[] = { 8, 15, 22 };
        CGFloat knobs[] = { 10, 20, 13 };
        for (int i = 0; i < 3; i++) {
            UIBezierPath *line = [UIBezierPath bezierPath];
            [line moveToPoint:CGPointMake(4, ys[i])];
            [line addLineToPoint:CGPointMake(26, ys[i])];
            line.lineWidth = 2.2;
            line.lineCapStyle = kCGLineCapRound;
            [line stroke];

            [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(knobs[i] - 3.5, ys[i] - 3.5, 7, 7)] fill];
        }
    });
}

+ (UIImage *)flameIcon:(CGSize)size {
    return DLDrawImage(size, ^(CGContextRef ctx, CGFloat w, CGFloat h) {
        [[UIColor colorWithRed:1.0 green:0.50 blue:0.05 alpha:1.0] setFill];
        UIBezierPath *p = [UIBezierPath bezierPath];
        [p moveToPoint:CGPointMake(w * 0.52, h * 0.08)];
        [p addCurveToPoint:CGPointMake(w * 0.84, h * 0.62)
             controlPoint1:CGPointMake(w * 0.78, h * 0.26)
             controlPoint2:CGPointMake(w * 0.88, h * 0.44)];
        [p addCurveToPoint:CGPointMake(w * 0.50, h * 0.92)
             controlPoint1:CGPointMake(w * 0.82, h * 0.80)
             controlPoint2:CGPointMake(w * 0.68, h * 0.92)];
        [p addCurveToPoint:CGPointMake(w * 0.16, h * 0.60)
             controlPoint1:CGPointMake(w * 0.30, h * 0.92)
             controlPoint2:CGPointMake(w * 0.16, h * 0.78)];
        [p addCurveToPoint:CGPointMake(w * 0.52, h * 0.08)
             controlPoint1:CGPointMake(w * 0.16, h * 0.38)
             controlPoint2:CGPointMake(w * 0.38, h * 0.24)];
        [p closePath];
        [p fill];

        [[UIColor colorWithRed:1.0 green:0.82 blue:0.15 alpha:1.0] setFill];
        [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(w * 0.36, h * 0.52, w * 0.28, h * 0.34)] fill];
    });
}

+ (UIImage *)gemIcon:(CGSize)size {
    return DLDrawImage(size, ^(CGContextRef ctx, CGFloat w, CGFloat h) {
        [[UIColor colorWithRed:0.12 green:0.65 blue:0.96 alpha:1.0] setFill];
        UIBezierPath *p = [UIBezierPath bezierPath];
        [p moveToPoint:CGPointMake(w * 0.28, h * 0.16)];
        [p addLineToPoint:CGPointMake(w * 0.72, h * 0.16)];
        [p addLineToPoint:CGPointMake(w * 0.90, h * 0.40)];
        [p addLineToPoint:CGPointMake(w * 0.50, h * 0.88)];
        [p addLineToPoint:CGPointMake(w * 0.10, h * 0.40)];
        [p closePath];
        [p fill];

        [[UIColor colorWithWhite:1.0 alpha:0.35] setFill];
        UIBezierPath *top = [UIBezierPath bezierPath];
        [top moveToPoint:CGPointMake(w * 0.28, h * 0.16)];
        [top addLineToPoint:CGPointMake(w * 0.72, h * 0.16)];
        [top addLineToPoint:CGPointMake(w * 0.50, h * 0.42)];
        [top closePath];
        [top fill];
    });
}

+ (UIImage *)heartIcon:(CGSize)size {
    return DLDrawImage(size, ^(CGContextRef ctx, CGFloat w, CGFloat h) {
        [[UIColor colorWithRed:0.92 green:0.18 blue:0.24 alpha:1.0] setFill];
        UIBezierPath *p = [UIBezierPath bezierPath];
        [p moveToPoint:CGPointMake(w * 0.50, h * 0.86)];
        [p addCurveToPoint:CGPointMake(w * 0.10, h * 0.36)
             controlPoint1:CGPointMake(w * 0.20, h * 0.66)
             controlPoint2:CGPointMake(w * 0.10, h * 0.48)];
        [p addArcWithCenter:CGPointMake(w * 0.30, h * 0.34) radius:w * 0.20 startAngle:M_PI endAngle:0 clockwise:YES];
        [p addArcWithCenter:CGPointMake(w * 0.70, h * 0.34) radius:w * 0.20 startAngle:M_PI endAngle:0 clockwise:YES];
        [p addCurveToPoint:CGPointMake(w * 0.50, h * 0.86)
             controlPoint1:CGPointMake(w * 0.90, h * 0.48)
             controlPoint2:CGPointMake(w * 0.80, h * 0.66)];
        [p closePath];
        [p fill];
    });
}

+ (UIImage *)crownIcon:(CGSize)size {
    return DLDrawImage(size, ^(CGContextRef ctx, CGFloat w, CGFloat h) {
        [[UIColor colorWithRed:0.95 green:0.70 blue:0.05 alpha:1.0] setFill];
        UIBezierPath *p = [UIBezierPath bezierPath];
        [p moveToPoint:CGPointMake(w * 0.12, h * 0.78)];
        [p addLineToPoint:CGPointMake(w * 0.16, h * 0.28)];
        [p addLineToPoint:CGPointMake(w * 0.36, h * 0.52)];
        [p addLineToPoint:CGPointMake(w * 0.50, h * 0.20)];
        [p addLineToPoint:CGPointMake(w * 0.64, h * 0.52)];
        [p addLineToPoint:CGPointMake(w * 0.84, h * 0.28)];
        [p addLineToPoint:CGPointMake(w * 0.88, h * 0.78)];
        [p closePath];
        [p fill];
    });
}

+ (UIImage *)boltIcon:(CGSize)size color:(UIColor *)color {
    return DLDrawImage(size, ^(CGContextRef ctx, CGFloat w, CGFloat h) {
        [color setFill];
        UIBezierPath *p = [UIBezierPath bezierPath];
        [p moveToPoint:CGPointMake(w * 0.58, h * 0.08)];
        [p addLineToPoint:CGPointMake(w * 0.20, h * 0.54)];
        [p addLineToPoint:CGPointMake(w * 0.48, h * 0.54)];
        [p addLineToPoint:CGPointMake(w * 0.40, h * 0.92)];
        [p addLineToPoint:CGPointMake(w * 0.80, h * 0.44)];
        [p addLineToPoint:CGPointMake(w * 0.52, h * 0.44)];
        [p closePath];
        [p fill];
    });
}

+ (UIImage *)speakerIcon:(CGSize)size color:(UIColor *)color {
    return DLDrawImage(size, ^(CGContextRef ctx, CGFloat w, CGFloat h) {
        [color setFill];
        [color setStroke];
        UIBezierPath *spk = [UIBezierPath bezierPath];
        [spk moveToPoint:CGPointMake(w * 0.16, h * 0.38)];
        [spk addLineToPoint:CGPointMake(w * 0.32, h * 0.38)];
        [spk addLineToPoint:CGPointMake(w * 0.52, h * 0.20)];
        [spk addLineToPoint:CGPointMake(w * 0.52, h * 0.80)];
        [spk addLineToPoint:CGPointMake(w * 0.32, h * 0.62)];
        [spk addLineToPoint:CGPointMake(w * 0.16, h * 0.62)];
        [spk closePath];
        [spk fill];

        UIBezierPath *w1 = [UIBezierPath bezierPathWithArcCenter:CGPointMake(w * 0.52, h * 0.50)
                                                          radius:w * 0.16
                                                      startAngle:-M_PI * 0.32
                                                        endAngle:M_PI * 0.32
                                                       clockwise:YES];
        w1.lineWidth = 2.0;
        w1.lineCapStyle = kCGLineCapRound;
        [w1 stroke];

        UIBezierPath *w2 = [UIBezierPath bezierPathWithArcCenter:CGPointMake(w * 0.52, h * 0.50)
                                                          radius:w * 0.28
                                                      startAngle:-M_PI * 0.35
                                                        endAngle:M_PI * 0.35
                                                       clockwise:YES];
        w2.lineWidth = 2.0;
        w2.lineCapStyle = kCGLineCapRound;
        [w2 stroke];
    });
}

+ (UIImage *)mascotIcon:(CGSize)size {
    return DLDrawImage(size, ^(CGContextRef ctx, CGFloat w, CGFloat h) {
        // Friendly green scholar bird vector icon
        [[UIColor colorWithRed:0.35 green:0.78 blue:0.10 alpha:1.0] setFill];
        [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(w * 0.14, h * 0.18, w * 0.72, h * 0.68) cornerRadius:w * 0.32] fill];

        // Eyes
        [[UIColor whiteColor] setFill];
        [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(w * 0.24, h * 0.32, w * 0.22, h * 0.22)] fill];
        [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(w * 0.54, h * 0.32, w * 0.22, h * 0.22)] fill];

        [[UIColor colorWithRed:0.15 green:0.18 blue:0.22 alpha:1.0] setFill];
        [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(w * 0.31, h * 0.39, w * 0.09, h * 0.09)] fill];
        [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(w * 0.61, h * 0.39, w * 0.09, h * 0.09)] fill];

        // Beak
        [[UIColor colorWithRed:1.0 green:0.65 blue:0.05 alpha:1.0] setFill];
        UIBezierPath *beak = [UIBezierPath bezierPath];
        [beak moveToPoint:CGPointMake(w * 0.43, h * 0.52)];
        [beak addLineToPoint:CGPointMake(w * 0.57, h * 0.52)];
        [beak addLineToPoint:CGPointMake(w * 0.50, h * 0.63)];
        [beak closePath];
        [beak fill];
    });
}

+ (UIImage *)flagIconForCourseId:(NSString *)courseId size:(CGSize)size {
    return DLDrawImage(size, ^(CGContextRef ctx, CGFloat w, CGFloat h) {
        NSString *target = [[courseId componentsSeparatedByString:@"_"] lastObject] ?: @"en";
        CGRect r = CGRectMake(0, 0, w, h);
        UIBezierPath *clip = [UIBezierPath bezierPathWithRoundedRect:r cornerRadius:3.0];
        [clip addClip];

        if ([target isEqualToString:@"en"]) {
            [[UIColor colorWithRed:0.05 green:0.18 blue:0.55 alpha:1.0] setFill];
            UIRectFill(r);
            [[UIColor whiteColor] setFill];
            UIRectFill(CGRectMake(0, h * 0.38, w, h * 0.24));
            UIRectFill(CGRectMake(w * 0.40, 0, w * 0.20, h));
            [[UIColor colorWithRed:0.82 green:0.10 blue:0.16 alpha:1.0] setFill];
            UIRectFill(CGRectMake(0, h * 0.43, w, h * 0.14));
            UIRectFill(CGRectMake(w * 0.44, 0, w * 0.12, h));
        } else if ([target isEqualToString:@"es"]) {
            [[UIColor colorWithRed:0.78 green:0.10 blue:0.12 alpha:1.0] setFill];
            UIRectFill(r);
            [[UIColor colorWithRed:0.98 green:0.78 blue:0.05 alpha:1.0] setFill];
            UIRectFill(CGRectMake(0, h * 0.25, w, h * 0.50));
        } else if ([target isEqualToString:@"de"]) {
            [[UIColor colorWithWhite:0.12 alpha:1.0] setFill];
            UIRectFill(CGRectMake(0, 0, w, h / 3.0));
            [[UIColor colorWithRed:0.85 green:0.10 blue:0.12 alpha:1.0] setFill];
            UIRectFill(CGRectMake(0, h / 3.0, w, h / 3.0));
            [[UIColor colorWithRed:0.98 green:0.80 blue:0.05 alpha:1.0] setFill];
            UIRectFill(CGRectMake(0, 2.0 * h / 3.0, w, h / 3.0));
        } else if ([target isEqualToString:@"fr"]) {
            [[UIColor colorWithRed:0.05 green:0.20 blue:0.65 alpha:1.0] setFill];
            UIRectFill(CGRectMake(0, 0, w / 3.0, h));
            [[UIColor whiteColor] setFill];
            UIRectFill(CGRectMake(w / 3.0, 0, w / 3.0, h));
            [[UIColor colorWithRed:0.88 green:0.12 blue:0.16 alpha:1.0] setFill];
            UIRectFill(CGRectMake(2.0 * w / 3.0, 0, w / 3.0, h));
        } else if ([target isEqualToString:@"cs"]) {
            [[UIColor whiteColor] setFill];
            UIRectFill(CGRectMake(0, 0, w, h * 0.5));
            [[UIColor colorWithRed:0.84 green:0.08 blue:0.12 alpha:1.0] setFill];
            UIRectFill(CGRectMake(0, h * 0.5, w, h * 0.5));
            [[UIColor colorWithRed:0.07 green:0.27 blue:0.49 alpha:1.0] setFill];
            UIBezierPath *tri = [UIBezierPath bezierPath];
            [tri moveToPoint:CGPointMake(0, 0)];
            [tri addLineToPoint:CGPointMake(w * 0.5, h * 0.5)];
            [tri addLineToPoint:CGPointMake(0, h)];
            [tri closePath];
            [tri fill];
        } else if ([target isEqualToString:@"ja"]) {
            [[UIColor whiteColor] setFill];
            UIRectFill(r);
            [[UIColor colorWithRed:0.85 green:0.05 blue:0.15 alpha:1.0] setFill];
            CGFloat d = MIN(w, h) * 0.56;
            [[UIBezierPath bezierPathWithOvalInRect:CGRectMake((w - d) / 2.0, (h - d) / 2.0, d, d)] fill];
        } else if ([target isEqualToString:@"it"]) {
            [[UIColor colorWithRed:0.05 green:0.58 blue:0.27 alpha:1.0] setFill];
            UIRectFill(CGRectMake(0, 0, w / 3.0, h));
            [[UIColor whiteColor] setFill];
            UIRectFill(CGRectMake(w / 3.0, 0, w / 3.0, h));
            [[UIColor colorWithRed:0.82 green:0.14 blue:0.18 alpha:1.0] setFill];
            UIRectFill(CGRectMake(2.0 * w / 3.0, 0, w / 3.0, h));
        } else if ([target isEqualToString:@"ru"]) {
            [[UIColor whiteColor] setFill];
            UIRectFill(CGRectMake(0, 0, w, h / 3.0));
            [[UIColor colorWithRed:0.05 green:0.25 blue:0.75 alpha:1.0] setFill];
            UIRectFill(CGRectMake(0, h / 3.0, w, h / 3.0));
            [[UIColor colorWithRed:0.85 green:0.12 blue:0.15 alpha:1.0] setFill];
            UIRectFill(CGRectMake(0, 2.0 * h / 3.0, w, h / 3.0));
        } else if ([target isEqualToString:@"pl"] || [target isEqualToString:@"id"]) {
            BOOL topWhite = [target isEqualToString:@"pl"];
            [topWhite ? [UIColor whiteColor] : [UIColor colorWithRed:0.85 green:0.10 blue:0.14 alpha:1.0] setFill];
            UIRectFill(CGRectMake(0, 0, w, h * 0.5));
            [!topWhite ? [UIColor whiteColor] : [UIColor colorWithRed:0.85 green:0.10 blue:0.14 alpha:1.0] setFill];
            UIRectFill(CGRectMake(0, h * 0.5, w, h * 0.5));
        } else if ([target isEqualToString:@"uk"]) {
            [[UIColor colorWithRed:0.05 green:0.42 blue:0.82 alpha:1.0] setFill];
            UIRectFill(CGRectMake(0, 0, w, h * 0.5));
            [[UIColor colorWithRed:0.98 green:0.82 blue:0.05 alpha:1.0] setFill];
            UIRectFill(CGRectMake(0, h * 0.5, w, h * 0.5));
        } else if ([target isEqualToString:@"nl"]) {
            [[UIColor colorWithRed:0.75 green:0.10 blue:0.16 alpha:1.0] setFill];
            UIRectFill(CGRectMake(0, 0, w, h / 3.0));
            [[UIColor whiteColor] setFill];
            UIRectFill(CGRectMake(0, h / 3.0, w, h / 3.0));
            [[UIColor colorWithRed:0.10 green:0.28 blue:0.65 alpha:1.0] setFill];
            UIRectFill(CGRectMake(0, 2.0 * h / 3.0, w, h / 3.0));
        } else if ([target isEqualToString:@"hu"]) {
            [[UIColor colorWithRed:0.80 green:0.14 blue:0.18 alpha:1.0] setFill];
            UIRectFill(CGRectMake(0, 0, w, h / 3.0));
            [[UIColor whiteColor] setFill];
            UIRectFill(CGRectMake(0, h / 3.0, w, h / 3.0));
            [[UIColor colorWithRed:0.15 green:0.55 blue:0.25 alpha:1.0] setFill];
            UIRectFill(CGRectMake(0, 2.0 * h / 3.0, w, h / 3.0));
        } else if ([target isEqualToString:@"ro"]) {
            [[UIColor colorWithRed:0.05 green:0.22 blue:0.65 alpha:1.0] setFill];
            UIRectFill(CGRectMake(0, 0, w / 3.0, h));
            [[UIColor colorWithRed:0.98 green:0.80 blue:0.05 alpha:1.0] setFill];
            UIRectFill(CGRectMake(w / 3.0, 0, w / 3.0, h));
            [[UIColor colorWithRed:0.85 green:0.10 blue:0.15 alpha:1.0] setFill];
            UIRectFill(CGRectMake(2.0 * w / 3.0, 0, w / 3.0, h));
        } else if ([target isEqualToString:@"pt"]) {
            [[UIColor colorWithRed:0.05 green:0.48 blue:0.20 alpha:1.0] setFill];
            UIRectFill(CGRectMake(0, 0, w * 0.4, h));
            [[UIColor colorWithRed:0.85 green:0.10 blue:0.14 alpha:1.0] setFill];
            UIRectFill(CGRectMake(w * 0.4, 0, w * 0.6, h));
            [[UIColor colorWithRed:0.98 green:0.82 blue:0.08 alpha:1.0] setFill];
            [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(w * 0.28, h * 0.28, w * 0.24, h * 0.44)] fill];
        } else if ([target isEqualToString:@"sv"] || [target isEqualToString:@"fi"] || [target isEqualToString:@"da"] || [target isEqualToString:@"no"]) {
            UIColor *bg = [target isEqualToString:@"sv"] ? [UIColor colorWithRed:0.05 green:0.42 blue:0.75 alpha:1.0] :
                          ([target isEqualToString:@"fi"] ? [UIColor whiteColor] : [UIColor colorWithRed:0.82 green:0.10 blue:0.16 alpha:1.0]);
            UIColor *cross = [target isEqualToString:@"sv"] ? [UIColor colorWithRed:0.98 green:0.80 blue:0.05 alpha:1.0] :
                             ([target isEqualToString:@"fi"] ? [UIColor colorWithRed:0.05 green:0.25 blue:0.65 alpha:1.0] : [UIColor whiteColor]);
            [bg setFill];
            UIRectFill(r);
            [cross setFill];
            UIRectFill(CGRectMake(0, h * 0.38, w, h * 0.24));
            UIRectFill(CGRectMake(w * 0.28, 0, w * 0.18, h));
        } else if ([target isEqualToString:@"ko"]) {
            [[UIColor whiteColor] setFill];
            UIRectFill(r);
            [[UIColor colorWithRed:0.85 green:0.10 blue:0.18 alpha:1.0] setFill];
            CGFloat d = MIN(w, h) * 0.54;
            [[UIBezierPath bezierPathWithOvalInRect:CGRectMake((w - d) / 2.0, (h - d) / 2.0, d, d)] fill];
            [[UIColor colorWithRed:0.05 green:0.25 blue:0.68 alpha:1.0] setFill];
            UIRectFill(CGRectMake((w - d) / 2.0, h * 0.5, d, d * 0.5));
        } else if ([target isEqualToString:@"zh"] || [target isEqualToString:@"tr"] || [target isEqualToString:@"vi"]) {
            [[UIColor colorWithRed:0.86 green:0.10 blue:0.14 alpha:1.0] setFill];
            UIRectFill(r);
            [[UIColor colorWithRed:0.98 green:0.82 blue:0.08 alpha:1.0] setFill];
            CGFloat d = MIN(w, h) * 0.38;
            [[UIBezierPath bezierPathWithOvalInRect:CGRectMake((w - d) / 2.0, (h - d) / 2.0, d, d)] fill];
        } else if ([target isEqualToString:@"ga"] || [target isEqualToString:@"hi"]) {
            [[UIColor colorWithRed:0.10 green:0.62 blue:0.28 alpha:1.0] setFill];
            UIRectFill(CGRectMake(0, 0, w / 3.0, h));
            [[UIColor whiteColor] setFill];
            UIRectFill(CGRectMake(w / 3.0, 0, w / 3.0, h));
            [[UIColor colorWithRed:0.96 green:0.52 blue:0.08 alpha:1.0] setFill];
            UIRectFill(CGRectMake(2.0 * w / 3.0, 0, w / 3.0, h));
        } else {
            // Distinct color hash per language code + crisp 2-letter code badge
            NSUInteger hash = [target hash];
            CGFloat hue = (hash % 360) / 360.0;
            [[UIColor colorWithHue:hue saturation:0.75 brightness:0.78 alpha:1.0] setFill];
            UIRectFill(r);
            [[UIColor colorWithWhite:1.0 alpha:0.25] setFill];
            UIRectFill(CGRectMake(0, 0, w, h * 0.45));
            NSString *up = [[target substringToIndex:MIN((NSUInteger)2, target.length)] uppercaseString];
            [[UIColor whiteColor] setFill];
            UIFont *f = [UIFont boldSystemFontOfSize:MAX(8.0, h * 0.52)];
            CGSize tSz = [up sizeWithFont:f];
            [up drawAtPoint:CGPointMake((w - tSz.width) / 2.0, (h - tSz.height) / 2.0) withFont:f];
        }
        [[UIColor colorWithWhite:0.0 alpha:0.18] setStroke];
        clip.lineWidth = 1.0;
        [clip stroke];
    });
}

+ (UIImage *)skillIconForTitle:(NSString *)title index:(NSInteger)index {
    NSString *low = [title lowercaseString] ?: @"";
    NSInteger kind = index % 10;
    if ([low rangeOfString:@"home"].location != NSNotFound || [low rangeOfString:@"house"].location != NSNotFound || [low rangeOfString:@"city"].location != NSNotFound || [low rangeOfString:@"dom"].location != NSNotFound) {
        kind = 0; // House
    } else if ([low rangeOfString:@"food"].location != NSNotFound || [low rangeOfString:@"cafe"].location != NSNotFound || [low rangeOfString:@"drink"].location != NSNotFound || [low rangeOfString:@"restaur"].location != NSNotFound) {
        kind = 1; // Cup / Food
    } else if ([low rangeOfString:@"travel"].location != NSNotFound || [low rangeOfString:@"airport"].location != NSNotFound || [low rangeOfString:@"direction"].location != NSNotFound || [low rangeOfString:@"trip"].location != NSNotFound) {
        kind = 2; // Airplane / Compass
    } else if ([low rangeOfString:@"hello"].location != NSNotFound || [low rangeOfString:@"greet"].location != NSNotFound || [low rangeOfString:@"talk"].location != NSNotFound || [low rangeOfString:@"chat"].location != NSNotFound || [low rangeOfString:@"phrase"].location != NSNotFound) {
        kind = 3; // Speech bubble
    } else if ([low rangeOfString:@"family"].location != NSNotFound || [low rangeOfString:@"people"].location != NSNotFound || [low rangeOfString:@"friend"].location != NSNotFound) {
        kind = 4; // People
    } else if ([low rangeOfString:@"shop"].location != NSNotFound || [low rangeOfString:@"clothes"].location != NSNotFound || [low rangeOfString:@"money"].location != NSNotFound || [low rangeOfString:@"buy"].location != NSNotFound) {
        kind = 5; // Shopping bag
    } else if ([low rangeOfString:@"time"].location != NSNotFound || [low rangeOfString:@"day"].location != NSNotFound || [low rangeOfString:@"routine"].location != NSNotFound || [low rangeOfString:@"plan"].location != NSNotFound) {
        kind = 6; // Clock
    } else if ([low rangeOfString:@"work"].location != NSNotFound || [low rangeOfString:@"job"].location != NSNotFound || [low rangeOfString:@"office"].location != NSNotFound) {
        kind = 7; // Briefcase
    } else if ([low rangeOfString:@"school"].location != NSNotFound || [low rangeOfString:@"study"].location != NSNotFound || [low rangeOfString:@"book"].location != NSNotFound) {
        kind = 8; // Book
    }

    return DLDrawImage(CGSizeMake(30, 30), ^(CGContextRef ctx, CGFloat w, CGFloat h) {
        UIColor *primary = [UIColor colorWithRed:0.15 green:0.48 blue:0.85 alpha:1.0];
        [primary setFill];
        [primary setStroke];

        switch (kind) {
            case 0: { // House
                UIBezierPath *roof = [UIBezierPath bezierPath];
                [roof moveToPoint:CGPointMake(4, 15)];
                [roof addLineToPoint:CGPointMake(15, 5)];
                [roof addLineToPoint:CGPointMake(26, 15)];
                [roof closePath];
                [roof fill];
                [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(7, 14, 16, 12) cornerRadius:2.0] fill];
                [[UIColor whiteColor] setFill];
                [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(13, 19, 4, 7) cornerRadius:1.0] fill];
                break;
            }
            case 1: { // Coffee Cup
                [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(6, 10, 14, 13) cornerRadius:3.0] fill];
                UIBezierPath *handle = [UIBezierPath bezierPathWithArcCenter:CGPointMake(20, 16) radius:3.5 startAngle:-M_PI_2 endAngle:M_PI_2 clockwise:YES];
                handle.lineWidth = 2.2;
                [handle stroke];
                [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(4, 24, 18, 2.5) cornerRadius:1.2] fill];
                break;
            }
            case 2: { // Airplane / Navigation Arrow
                UIBezierPath *plane = [UIBezierPath bezierPath];
                [plane moveToPoint:CGPointMake(25, 5)];
                [plane addLineToPoint:CGPointMake(4, 14)];
                [plane addLineToPoint:CGPointMake(13, 17)];
                [plane addLineToPoint:CGPointMake(16, 26)];
                [plane closePath];
                [plane fill];
                break;
            }
            case 3: { // Speech Bubble
                UIBezierPath *bub = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(4, 6, 22, 15) cornerRadius:6.0];
                [bub fill];
                UIBezierPath *tail = [UIBezierPath bezierPath];
                [tail moveToPoint:CGPointMake(9, 20)];
                [tail addLineToPoint:CGPointMake(6, 26)];
                [tail addLineToPoint:CGPointMake(15, 20)];
                [tail closePath];
                [tail fill];
                [[UIColor whiteColor] setFill];
                [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(9, 12, 2.5, 2.5)] fill];
                [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(14, 12, 2.5, 2.5)] fill];
                [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(19, 12, 2.5, 2.5)] fill];
                break;
            }
            case 4: { // People
                [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(10, 5, 10, 10)] fill];
                UIBezierPath *sh = [UIBezierPath bezierPath];
                [sh moveToPoint:CGPointMake(5, 25)];
                [sh addCurveToPoint:CGPointMake(25, 25) controlPoint1:CGPointMake(5, 16) controlPoint2:CGPointMake(25, 16)];
                [sh closePath];
                [sh fill];
                break;
            }
            case 5: { // Shopping Bag
                [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(6, 11, 18, 15) cornerRadius:2.5] fill];
                UIBezierPath *hnd = [UIBezierPath bezierPathWithArcCenter:CGPointMake(15, 11) radius:4.5 startAngle:M_PI endAngle:0 clockwise:YES];
                hnd.lineWidth = 2.2;
                [hnd stroke];
                break;
            }
            case 6: { // Clock
                UIBezierPath *c = [UIBezierPath bezierPathWithOvalInRect:CGRectMake(4, 4, 22, 22)];
                c.lineWidth = 2.5;
                [c stroke];
                UIBezierPath *hands = [UIBezierPath bezierPath];
                [hands moveToPoint:CGPointMake(15, 9)];
                [hands addLineToPoint:CGPointMake(15, 15)];
                [hands addLineToPoint:CGPointMake(20, 18)];
                hands.lineWidth = 2.2;
                hands.lineCapStyle = kCGLineCapRound;
                [hands stroke];
                break;
            }
            case 7: { // Briefcase
                [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(5, 10, 20, 15) cornerRadius:2.5] fill];
                UIBezierPath *top = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(11, 6, 8, 5) cornerRadius:1.5];
                top.lineWidth = 2.0;
                [top stroke];
                [[UIColor whiteColor] setFill];
                [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(13, 16, 4, 3) cornerRadius:1.0] fill];
                break;
            }
            case 8: { // Book
                [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(6, 5, 18, 20) cornerRadius:2.5] fill];
                [[UIColor whiteColor] setFill];
                UIRectFill(CGRectMake(9, 8, 12, 2));
                UIRectFill(CGRectMake(9, 12, 10, 2));
                break;
            }
            default: { // 5-Point Star
                UIBezierPath *star = [UIBezierPath bezierPath];
                CGFloat cx = 15.0, cy = 15.0, rOut = 11.0, rIn = 4.8;
                for (int i = 0; i < 10; i++) {
                    CGFloat angle = -M_PI_2 + i * (M_PI / 5.0);
                    CGFloat r = (i % 2 == 0) ? rOut : rIn;
                    CGPoint pt = CGPointMake(cx + cos(angle) * r, cy + sin(angle) * r);
                    if (i == 0) [star moveToPoint:pt];
                    else [star addLineToPoint:pt];
                }
                [star closePath];
                [star fill];
                break;
            }
        }
    });
}

#pragma mark - iOS 6 Aqua Skeuomorphic Styling

+ (UIColor *)aquaNavigationBarTintColor {
    return [UIColor colorWithRed:0.28 green:0.70 blue:0.08 alpha:1.0];
}

+ (UIColor *)aquaPinstripeBackgroundColor {
    static UIColor *pattern = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        CGSize sz = CGSizeMake(7.0, 4.0);
        UIGraphicsBeginImageContextWithOptions(sz, YES, 0.0);
        [[UIColor colorWithRed:0.93 green:0.96 blue:0.91 alpha:1.0] setFill];
        UIRectFill(CGRectMake(0, 0, sz.width, sz.height));
        [[UIColor colorWithRed:0.90 green:0.94 blue:0.88 alpha:1.0] setFill];
        UIRectFill(CGRectMake(0, 0, 1.0, sz.height));
        UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
        UIGraphicsEndImageContext();
        pattern = [UIColor colorWithPatternImage:img];
    });
    return pattern;
}

+ (void)styleAquaNavigationBar:(UINavigationBar *)navBar {
    if (!navBar) return;
    navBar.barStyle = UIBarStyleDefault;
    navBar.tintColor = [self aquaNavigationBarTintColor];
    if ([navBar respondsToSelector:@selector(setBarTintColor:)]) {
        [navBar setBarTintColor:[self aquaNavigationBarTintColor]];
    }
    if ([navBar respondsToSelector:@selector(setTranslucent:)]) {
        navBar.translucent = NO;
    }
    NSDictionary *attrs = @{
        UITextAttributeTextColor: [UIColor whiteColor],
        UITextAttributeTextShadowColor: [UIColor colorWithWhite:0.0 alpha:0.65],
        UITextAttributeTextShadowOffset: [NSValue valueWithUIOffset:UIOffsetMake(0, -1)]
    };
    [navBar setTitleTextAttributes:attrs];
}

+ (void)styleAquaButton:(UIButton *)btn baseColor:(UIColor *)color {
    if (!btn) return;
    btn.backgroundColor = color;
    btn.layer.cornerRadius = 9.0;
    btn.layer.borderWidth = 1.0;
    btn.layer.borderColor = [UIColor colorWithWhite:0.0 alpha:0.35].CGColor;
    btn.layer.shadowColor = [UIColor blackColor].CGColor;
    btn.layer.shadowOffset = CGSizeMake(0, 1.5);
    btn.layer.shadowOpacity = 0.28;
    btn.layer.shadowRadius = 1.5;
    [btn setTitleShadowColor:[UIColor colorWithWhite:0.0 alpha:0.55] forState:UIControlStateNormal];
    btn.titleLabel.shadowOffset = CGSizeMake(0, -1);

    // Remove old gloss layer if present
    for (CALayer *sub in [btn.layer.sublayers copy]) {
        if ([sub.name isEqualToString:@"DLAquaGloss"]) {
            [sub removeFromSuperlayer];
        }
    }

    CAGradientLayer *gloss = [CAGradientLayer layer];
    gloss.name = @"DLAquaGloss";
    gloss.frame = btn.bounds;
    gloss.cornerRadius = 9.0;
    gloss.colors = @[
        (id)[UIColor colorWithWhite:1.0 alpha:0.58].CGColor,
        (id)[UIColor colorWithWhite:1.0 alpha:0.18].CGColor,
        (id)[UIColor colorWithWhite:1.0 alpha:0.0].CGColor,
        (id)[UIColor colorWithWhite:0.0 alpha:0.12].CGColor
    ];
    gloss.locations = @[@0.0, @0.49, @0.50, @1.0];
    [btn.layer insertSublayer:gloss atIndex:0];
}

@end
