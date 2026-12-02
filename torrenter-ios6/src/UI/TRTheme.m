#import "TRTheme.h"
#import "TRCommon.h"
#import "TRSettings.h"

@implementation TRTheme

+ (instancetype)shared
{
    static TRTheme *shared;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        shared = [[TRTheme alloc] init];
    });
    return shared;
}

- (BOOL)isDark
{
    return [TRSettings sharedSettings].isDarkMode;
}

- (void)setDark:(BOOL)dark
{
    if ([TRSettings sharedSettings].isDarkMode != dark) {
        [TRSettings sharedSettings].isDarkMode = dark;
        [[TRSettings sharedSettings] save];
        [[NSNotificationCenter defaultCenter] postNotificationName:TRThemeDidChangeNotification object:self];
    }
}

#pragma mark - Colors

- (UIColor *)backgroundColor
{
    return self.isDark ? [UIColor colorWithRed:0.11 green:0.13 blue:0.15 alpha:1.0] :
                         [UIColor colorWithRed:0.90 green:0.92 blue:0.94 alpha:1.0];
}

- (UIColor *)tableBackgroundColor
{
    return self.isDark ? [UIColor colorWithRed:0.13 green:0.15 blue:0.18 alpha:1.0] :
                         [UIColor colorWithRed:0.94 green:0.95 blue:0.96 alpha:1.0];
}

- (UIColor *)cellBackgroundColor
{
    return self.isDark ? [UIColor colorWithRed:0.18 green:0.21 blue:0.25 alpha:1.0] :
                         [UIColor whiteColor];
}

- (UIColor *)primaryTextColor
{
    return self.isDark ? [UIColor colorWithRed:0.94 green:0.96 blue:0.98 alpha:1.0] :
                         [UIColor colorWithRed:0.12 green:0.14 blue:0.16 alpha:1.0];
}

- (UIColor *)secondaryTextColor
{
    return self.isDark ? [UIColor colorWithRed:0.60 green:0.65 blue:0.72 alpha:1.0] :
                         [UIColor colorWithRed:0.45 green:0.48 blue:0.52 alpha:1.0];
}

- (UIColor *)separatorColor
{
    return self.isDark ? [UIColor colorWithRed:0.24 green:0.27 blue:0.32 alpha:1.0] :
                         [UIColor colorWithRed:0.82 green:0.84 blue:0.86 alpha:1.0];
}

- (UIColor *)accentColor
{
    return [self bratGreenColor];
}

- (UIColor *)bratGreenColor
{
    // Charli XCX Brat green (#8ACE00)
    return [UIColor colorWithRed:138.0/255.0 green:206.0/255.0 blue:0.0/255.0 alpha:1.0];
}

- (UIColor *)emeraldColor
{
    return [self bratGreenColor];
}

- (UIColor *)downloadingBlueColor
{
    return [UIColor colorWithRed:0.18 green:0.52 blue:0.92 alpha:1.0];
}

- (UIColor *)seedingGreenColor
{
    return [self bratGreenColor];
}

- (UIColor *)pausedGreyColor
{
    return [UIColor colorWithRed:0.50 green:0.54 blue:0.60 alpha:1.0];
}

- (UIColor *)checkingOrangeColor
{
    return [UIColor colorWithRed:0.92 green:0.55 blue:0.18 alpha:1.0];
}

- (UIColor *)errorRedColor
{
    return [UIColor colorWithRed:0.86 green:0.24 blue:0.24 alpha:1.0];
}

#pragma mark - Dynamic Graphics

- (UIImage *)pillImageWithColor:(UIColor *)color text:(NSString *)text font:(UIFont *)font
{
    if (!text.length) return nil;
    if (!font) font = [UIFont boldSystemFontOfSize:11];

    CGSize textSize = [text sizeWithFont:font];
    CGFloat padX = 8.0;
    CGFloat padY = 3.0;
    CGSize pillSize = CGSizeMake(ceil(textSize.width + padX * 2), ceil(textSize.height + padY * 2));

    UIGraphicsBeginImageContextWithOptions(pillSize, NO, 0.0);
    CGContextRef ctx = UIGraphicsGetCurrentContext();

    CGRect pillRect = CGRectMake(0, 0, pillSize.width, pillSize.height);
    CGFloat radius = pillSize.height / 2.0;

    UIBezierPath *path = [UIBezierPath bezierPathWithRoundedRect:pillRect cornerRadius:radius];
    [color setFill];
    [path fill];

    // Inner top highlight for skeuomorphic depth
    CGContextSaveGState(ctx);
    [path addClip];
    CGContextSetStrokeColorWithColor(ctx, [UIColor colorWithWhite:1.0 alpha:0.35].CGColor);
    CGContextSetLineWidth(ctx, 1.0);
    CGContextStrokeRect(ctx, CGRectInset(pillRect, 0.5, 0.5));
    CGContextRestoreGState(ctx);

    // Text with subtle shadow
    [[UIColor colorWithWhite:0.0 alpha:0.3] setFill];
    [text drawInRect:CGRectOffset(CGRectInset(pillRect, padX, padY), 0, 1) withFont:font lineBreakMode:UILineBreakModeTailTruncation alignment:UITextAlignmentCenter];
    [[UIColor whiteColor] setFill];
    [text drawInRect:CGRectInset(pillRect, padX, padY) withFont:font lineBreakMode:UILineBreakModeTailTruncation alignment:UITextAlignmentCenter];

    UIImage *image = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return image;
}

- (void)drawGlossyProgressBarInRect:(CGRect)rect progress:(double)progress animatedStripes:(BOOL)animated
{
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    CGFloat p = (progress > 1.0) ? 1.0 : (progress < 0.0 ? 0.0 : progress);

    // Track background
    UIBezierPath *trackPath = [UIBezierPath bezierPathWithRoundedRect:rect cornerRadius:rect.size.height / 2.0];
    [[UIColor colorWithWhite:0.2 alpha:0.25] setFill];
    [trackPath fill];

    if (p <= 0.0) return;

    CGRect fillRect = CGRectMake(rect.origin.x, rect.origin.y, rect.size.width * p, rect.size.height);
    UIBezierPath *fillPath = [UIBezierPath bezierPathWithRoundedRect:fillRect cornerRadius:rect.size.height / 2.0];

    CGContextSaveGState(ctx);
    [fillPath addClip];

    // Gradient fill: Brat green gloss
    UIColor *topCol = [UIColor colorWithRed:166.0/255.0 green:235.0/255.0 blue:10.0/255.0 alpha:1.0];
    UIColor *botCol = [UIColor colorWithRed:118.0/255.0 green:184.0/255.0 blue:0.0/255.0 alpha:1.0];
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGFloat components[8];
    [topCol getRed:&components[0] green:&components[1] blue:&components[2] alpha:&components[3]];
    [botCol getRed:&components[4] green:&components[5] blue:&components[6] alpha:&components[7]];
    CGGradientRef grad = CGGradientCreateWithColorComponents(cs, components, NULL, 2);
    CGContextDrawLinearGradient(ctx, grad, CGPointMake(fillRect.origin.x, fillRect.origin.y), CGPointMake(fillRect.origin.x, CGRectGetMaxY(fillRect)), 0);
    CGGradientRelease(grad);
    CGColorSpaceRelease(cs);

    // Top specular shine
    CGRect shineRect = CGRectMake(fillRect.origin.x, fillRect.origin.y, fillRect.size.width, fillRect.size.height * 0.45);
    [[UIColor colorWithWhite:1.0 alpha:0.35] setFill];
    UIRectFillUsingBlendMode(shineRect, kCGBlendModeNormal);

    CGContextRestoreGState(ctx);
}

- (UIImage *)glossyButtonImageWithColor:(UIColor *)color highlighted:(BOOL)highlighted
{
    CGSize size = CGSizeMake(60, 32);
    UIGraphicsBeginImageContextWithOptions(size, NO, 0.0);
    CGContextRef ctx = UIGraphicsGetCurrentContext();

    CGRect rect = CGRectMake(0, 0, size.width, size.height);
    UIBezierPath *path = [UIBezierPath bezierPathWithRoundedRect:rect cornerRadius:5.0];
    [color setFill];
    [path fill];

    // Subtle gradient overlay
    CGContextSaveGState(ctx);
    [path addClip];
    CGRect shine = CGRectMake(0, 0, size.width, size.height * 0.5);
    [[UIColor colorWithWhite:1.0 alpha:highlighted ? 0.1 : 0.25] setFill];
    UIRectFill(shine);
    CGContextRestoreGState(ctx);

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return [img resizableImageWithCapInsets:UIEdgeInsetsMake(10, 10, 10, 10)];
}

- (UIImage *)navigationBarBackgroundImage
{
    CGSize size = CGSizeMake(320, 44);
    UIGraphicsBeginImageContextWithOptions(size, NO, 0.0);
    CGContextRef ctx = UIGraphicsGetCurrentContext();

    UIColor *topColor = self.isDark ? [UIColor colorWithRed:0.18 green:0.20 blue:0.24 alpha:1.0] :
                                      [UIColor colorWithRed:148.0/255.0 green:214.0/255.0 blue:0.0/255.0 alpha:1.0];
    UIColor *botColor = self.isDark ? [UIColor colorWithRed:0.10 green:0.12 blue:0.15 alpha:1.0] :
                                      [UIColor colorWithRed:112.0/255.0 green:172.0/255.0 blue:0.0/255.0 alpha:1.0];

    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGFloat comps[8];
    [topColor getRed:&comps[0] green:&comps[1] blue:&comps[2] alpha:&comps[3]];
    [botColor getRed:&comps[4] green:&comps[5] blue:&comps[6] alpha:&comps[7]];
    CGGradientRef grad = CGGradientCreateWithColorComponents(cs, comps, NULL, 2);
    CGContextDrawLinearGradient(ctx, grad, CGPointZero, CGPointMake(0, 44), 0);
    CGGradientRelease(grad);
    CGColorSpaceRelease(cs);

    // Bottom 1px darker border
    [[UIColor colorWithWhite:0.0 alpha:0.4] setFill];
    UIRectFill(CGRectMake(0, 43, 320, 1));

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return [img resizableImageWithCapInsets:UIEdgeInsetsMake(0, 0, 0, 0)];
}

@end
