#pragma clang diagnostic ignored "-Wunguarded-availability"
#import "TSTheme.h"
#import "TSCommon.h"
#import "TSSettings.h"

@implementation TSTheme

+ (instancetype)shared
{
    static TSTheme *shared;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        shared = [[TSTheme alloc] init];
    });
    return shared;
}

- (BOOL)isDark
{
    return [TSSettings sharedSettings].isDarkMode;
}

- (void)setDark:(BOOL)dark
{
    if ([TSSettings sharedSettings].isDarkMode != dark) {
        [TSSettings sharedSettings].isDarkMode = dark;
        [[TSSettings sharedSettings] save];
        [[NSNotificationCenter defaultCenter] postNotificationName:TSThemeDidChangeNotification object:self];
    }
}

#pragma mark - Colors

- (UIColor *)backgroundColor
{
    return self.isDark ? [UIColor colorWithRed:0.11 green:0.12 blue:0.14 alpha:1.0] :
                         [UIColor colorWithRed:0.87 green:0.88 blue:0.90 alpha:1.0];
}

- (UIColor *)tableBackgroundColor
{
    return self.isDark ? [UIColor colorWithRed:0.14 green:0.15 blue:0.18 alpha:1.0] :
                         [UIColor colorWithRed:0.93 green:0.93 blue:0.95 alpha:1.0];
}

- (UIColor *)cellBackgroundColor
{
    return self.isDark ? [UIColor colorWithRed:0.18 green:0.20 blue:0.24 alpha:1.0] :
                         [UIColor whiteColor];
}

- (UIColor *)primaryTextColor
{
    return self.isDark ? [UIColor colorWithRed:0.95 green:0.96 blue:0.98 alpha:1.0] :
                         [UIColor colorWithRed:0.10 green:0.10 blue:0.12 alpha:1.0];
}

- (UIColor *)secondaryTextColor
{
    return self.isDark ? [UIColor colorWithRed:0.62 green:0.66 blue:0.73 alpha:1.0] :
                         [UIColor colorWithRed:0.45 green:0.48 blue:0.53 alpha:1.0];
}

- (UIColor *)separatorColor
{
    return self.isDark ? [UIColor colorWithRed:0.24 green:0.27 blue:0.32 alpha:1.0] :
                         [UIColor colorWithRed:0.82 green:0.84 blue:0.87 alpha:1.0];
}

- (UIColor *)accentColor
{
    return [UIColor colorWithRed:0.15 green:0.38 blue:0.92 alpha:1.0];
}

- (UIColor *)onlineGreenColor
{
    return [UIColor colorWithRed:0.18 green:0.72 blue:0.28 alpha:1.0];
}

- (UIColor *)offlineGreyColor
{
    return [UIColor colorWithRed:0.55 green:0.57 blue:0.62 alpha:1.0];
}

- (UIColor *)exitNodeBlueColor
{
    return [UIColor colorWithRed:0.00 green:0.52 blue:0.96 alpha:1.0];
}

- (UIColor *)sshPurpleColor
{
    return [UIColor colorWithRed:0.58 green:0.24 blue:0.88 alpha:1.0];
}

- (UIColor *)subnetOrangeColor
{
    return [UIColor colorWithRed:0.96 green:0.55 blue:0.12 alpha:1.0];
}

#pragma mark - Custom Graphics

- (UIImage *)pillImageWithColor:(UIColor *)color text:(NSString *)text font:(UIFont *)font
{
    if (!font) font = [UIFont boldSystemFontOfSize:11];
    CGSize textSize = [text sizeWithFont:font];
    CGFloat width = textSize.width + 12;
    CGFloat height = textSize.height + 4;
    if (height < 18) height = 18;

    UIGraphicsBeginImageContextWithOptions(CGSizeMake(width, height), NO, 0.0);
    CGContextRef ctx = UIGraphicsGetCurrentContext();

    CGRect rect = CGRectMake(0, 0, width, height);
    CGFloat radius = height / 2.0;

    // Drop shadow
    CGContextSetShadowWithColor(ctx, CGSizeMake(0, 1), 1.0, [UIColor colorWithWhite:0 alpha:0.25].CGColor);

    // Pill background path
    UIBezierPath *path = [UIBezierPath bezierPathWithRoundedRect:rect cornerRadius:radius];
    [color setFill];
    [path fill];

    // Inner gloss shine (top half)
    CGContextSaveGState(ctx);
    [path addClip];
    CGRect glossRect = CGRectMake(0, 0, width, height / 2.0);
    CGContextSetFillColorWithColor(ctx, [UIColor colorWithWhite:1.0 alpha:0.35].CGColor);
    CGContextFillRect(ctx, glossRect);
    CGContextRestoreGState(ctx);

    // Text (white with slight text shadow)
    CGContextSetShadowWithColor(ctx, CGSizeMake(0, -1), 0.5, [UIColor colorWithWhite:0 alpha:0.4].CGColor);
    [[UIColor whiteColor] set];
    CGRect textRect = CGRectMake((width - textSize.width) / 2.0, (height - textSize.height) / 2.0 - 0.5, textSize.width, textSize.height);
    [text drawInRect:textRect withFont:font];

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

- (UIImage *)osIconForOS:(NSString *)os isOnline:(BOOL)isOnline size:(CGSize)size
{
    CGFloat w = size.width > 0 ? size.width : 28;
    CGFloat h = size.height > 0 ? size.height : 28;
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(w, h), NO, 0.0);
    CGContextRef ctx = UIGraphicsGetCurrentContext();

    NSString *low = [os lowercaseString];
    UIColor *base = isOnline ? [self accentColor] : [self offlineGreyColor];

    // Rounded tile badge background
    CGRect tile = CGRectMake(1, 1, w - 2, h - 2);
    UIBezierPath *tilePath = [UIBezierPath bezierPathWithRoundedRect:tile cornerRadius:6.0];
    [base setFill];
    [tilePath fill];

    // Subtle gloss on tile
    CGContextSaveGState(ctx);
    [tilePath addClip];
    CGContextSetFillColorWithColor(ctx, [UIColor colorWithWhite:1.0 alpha:0.25].CGColor);
    CGContextFillRect(ctx, CGRectMake(1, 1, w - 2, (h - 2) / 2.0));
    CGContextRestoreGState(ctx);

    // Crisp vector / typographic OS glyphs (compatible with iOS 5-17)
    [[UIColor whiteColor] set];
    if ([low rangeOfString:@"windows"].location != NSNotFound) {
        CGFloat pw = (w - 14) / 2.0;
        CGFloat ph = (h - 14) / 2.0;
        CGContextFillRect(ctx, CGRectMake(6, 6, pw, ph));
        CGContextFillRect(ctx, CGRectMake(8 + pw, 6, pw, ph));
        CGContextFillRect(ctx, CGRectMake(6, 8 + ph, pw, ph));
        CGContextFillRect(ctx, CGRectMake(8 + pw, 8 + ph, pw, ph));
    } else {
        NSString *glyph = @"SRV";
        if ([low rangeOfString:@"ios"].location != NSNotFound) glyph = @"iOS";
        else if ([low rangeOfString:@"apple"].location != NSNotFound || [low rangeOfString:@"darwin"].location != NSNotFound || [low rangeOfString:@"macos"].location != NSNotFound) glyph = @"Mac";
        else if ([low rangeOfString:@"linux"].location != NSNotFound) glyph = @"LNX";
        else if ([low rangeOfString:@"android"].location != NSNotFound) glyph = @"AND";
        else if ([low rangeOfString:@"freebsd"].location != NSNotFound) glyph = @"BSD";

        UIFont *f = [UIFont boldSystemFontOfSize:10];
        CGSize s = [glyph sizeWithFont:f];
        [glyph drawInRect:CGRectMake((w - s.width)/2.0, (h - s.height)/2.0, s.width, s.height) withFont:f];
    }

    UIImage *result = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return result;
}

- (UIImage *)glossyButtonImageWithColor:(UIColor *)color highlighted:(BOOL)highlighted
{
    CGFloat w = 60, h = 32;
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(w, h), NO, 0.0);
    CGContextRef ctx = UIGraphicsGetCurrentContext();

    CGRect rect = CGRectMake(0, 0, w, h);
    UIBezierPath *path = [UIBezierPath bezierPathWithRoundedRect:rect cornerRadius:6.0];

    [color setFill];
    [path fill];

    // Gloss
    CGContextSaveGState(ctx);
    [path addClip];
    if (highlighted) {
        CGContextSetFillColorWithColor(ctx, [UIColor colorWithWhite:0 alpha:0.2].CGColor);
        CGContextFillRect(ctx, rect);
    } else {
        CGContextSetFillColorWithColor(ctx, [UIColor colorWithWhite:1.0 alpha:0.35].CGColor);
        CGContextFillRect(ctx, CGRectMake(0, 0, w, h / 2.0));
    }
    CGContextRestoreGState(ctx);

    // Border
    [[UIColor colorWithWhite:0 alpha:0.25] setStroke];
    path.lineWidth = 1.0;
    [path stroke];

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return TSStretchImage(img, UIEdgeInsetsMake(12, 12, 12, 12));
}

- (UIImage *)navigationBarBackgroundImage
{
    CGFloat h = 44;
    CGFloat w = 1;
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(w, h), YES, 0.0);
    CGContextRef ctx = UIGraphicsGetCurrentContext();

    UIColor *cTop = self.isDark ? [UIColor colorWithRed:0.20 green:0.22 blue:0.27 alpha:1.0] :
                                  [UIColor colorWithRed:0.43 green:0.51 blue:0.62 alpha:1.0];
    UIColor *cBot = self.isDark ? [UIColor colorWithRed:0.12 green:0.13 blue:0.16 alpha:1.0] :
                                  [UIColor colorWithRed:0.28 green:0.36 blue:0.47 alpha:1.0];

    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    NSArray *colors = @[(__bridge id)cTop.CGColor, (__bridge id)cBot.CGColor];
    CGFloat locs[] = {0.0, 1.0};
    CGGradientRef grad = CGGradientCreateWithColors(cs, (__bridge CFArrayRef)colors, locs);
    CGContextDrawLinearGradient(ctx, grad, CGPointMake(0, 0), CGPointMake(0, h), 0);
    CGGradientRelease(grad);
    CGColorSpaceRelease(cs);

    // 1px bottom shadow line
    CGContextSetFillColorWithColor(ctx, [UIColor colorWithWhite:0 alpha:0.5].CGColor);
    CGContextFillRect(ctx, CGRectMake(0, h - 1, w, 1));

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return [img resizableImageWithCapInsets:UIEdgeInsetsZero];
}

@end
