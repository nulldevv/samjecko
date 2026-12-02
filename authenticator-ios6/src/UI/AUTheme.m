#import "AUTheme.h"
#import "AUSettings.h"
#import <QuartzCore/QuartzCore.h>

@implementation AUTheme

+ (instancetype)sharedTheme {
    static AUTheme *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[AUTheme alloc] init];
    });
    return instance;
}

- (BOOL)isDark {
    return [AUSettings sharedSettings].darkTheme;
}

- (UIColor *)navBarTintColor {
    if (self.isDark) {
        return [UIColor colorWithRed:0.11 green:0.13 blue:0.17 alpha:1.0];
    }
    return [UIColor colorWithRed:0.22 green:0.35 blue:0.51 alpha:1.0];
}

- (UIColor *)backgroundColor {
    if (self.isDark) {
        return [UIColor colorWithRed:0.09 green:0.11 blue:0.14 alpha:1.0];
    }
    return [UIColor groupTableViewBackgroundColor];
}

- (UIColor *)tableBackgroundColor {
    if (self.isDark) {
        return [UIColor colorWithRed:0.10 green:0.12 blue:0.16 alpha:1.0];
    }
    return [UIColor colorWithRed:0.94 green:0.95 blue:0.96 alpha:1.0];
}

- (UIColor *)cellBackgroundColor {
    if (self.isDark) {
        return [UIColor colorWithRed:0.14 green:0.17 blue:0.22 alpha:1.0];
    }
    return [UIColor whiteColor];
}

- (UIColor *)cellCardTopHighlightColor {
    if (self.isDark) {
        return [UIColor colorWithWhite:1.0 alpha:0.08];
    }
    return [UIColor colorWithWhite:1.0 alpha:0.9];
}

- (UIColor *)cellCardBorderColor {
    if (self.isDark) {
        return [UIColor colorWithRed:0.07 green:0.09 blue:0.12 alpha:1.0];
    }
    return [UIColor colorWithRed:0.82 green:0.84 blue:0.87 alpha:1.0];
}

- (UIColor *)cardBackgroundColor {
    if (self.isDark) {
        return [UIColor colorWithRed:0.15 green:0.18 blue:0.24 alpha:1.0];
    }
    return [UIColor whiteColor];
}

- (UIColor *)primaryTextColor {
    if (self.isDark) {
        return [UIColor colorWithRed:0.94 green:0.96 blue:0.98 alpha:1.0];
    }
    return [UIColor colorWithRed:0.12 green:0.14 blue:0.18 alpha:1.0];
}

- (UIColor *)secondaryTextColor {
    if (self.isDark) {
        return [UIColor colorWithRed:0.58 green:0.64 blue:0.72 alpha:1.0];
    }
    return [UIColor colorWithRed:0.45 green:0.48 blue:0.54 alpha:1.0];
}

- (UIColor *)separatorColor {
    if (self.isDark) {
        return [UIColor colorWithRed:0.18 green:0.21 blue:0.27 alpha:1.0];
    }
    return [UIColor colorWithRed:0.83 green:0.85 blue:0.88 alpha:1.0];
}

- (UIColor *)codeTextColor {
    return [self lcdDigitColor];
}

#pragma mark - Typography Shadows

- (UIColor *)textShadowColor {
    if (self.isDark) {
        return [UIColor colorWithWhite:0.0 alpha:0.75];
    }
    return [UIColor colorWithWhite:1.0 alpha:0.85];
}

- (CGSize)textShadowOffset {
    if (self.isDark) {
        return CGSizeMake(0, -1);
    }
    return CGSizeMake(0, 1);
}

#pragma mark - Hardware LCD Readout Container

- (UIColor *)lcdContainerBackgroundColor {
    if (self.isDark) {
        return [UIColor colorWithRed:0.07 green:0.09 blue:0.12 alpha:1.0];
    }
    return [UIColor colorWithRed:0.93 green:0.95 blue:0.98 alpha:1.0];
}

- (UIColor *)lcdContainerBorderColor {
    if (self.isDark) {
        return [UIColor colorWithRed:0.18 green:0.22 blue:0.28 alpha:1.0];
    }
    return [UIColor colorWithRed:0.76 green:0.80 blue:0.86 alpha:1.0];
}

- (UIColor *)lcdContainerInnerShadowColor {
    if (self.isDark) {
        return [UIColor colorWithWhite:0.0 alpha:0.5];
    }
    return [UIColor colorWithWhite:0.0 alpha:0.08];
}

- (UIColor *)lcdDigitColor {
    if (self.isDark) {
        // Glowing cyan phosphor
        return [UIColor colorWithRed:0.0 green:0.88 blue:0.82 alpha:1.0];
    }
    // High contrast rich sapphire
    return [UIColor colorWithRed:0.08 green:0.32 blue:0.72 alpha:1.0];
}

- (UIColor *)lcdDigitShadowColor {
    if (self.isDark) {
        return [UIColor colorWithRed:0.0 green:0.65 blue:0.60 alpha:0.45];
    }
    return [UIColor colorWithWhite:1.0 alpha:0.8];
}

- (CGSize)lcdDigitShadowOffset {
    if (self.isDark) {
        return CGSizeMake(0, 0); // Subtle glow
    }
    return CGSizeMake(0, 1);
}

#pragma mark - Ring Colors

- (UIColor *)ringNormalColor {
    if (self.isDark) {
        return [UIColor colorWithRed:0.0 green:0.85 blue:0.80 alpha:1.0];
    }
    return [UIColor colorWithRed:0.12 green:0.52 blue:0.90 alpha:1.0];
}

- (UIColor *)ringWarningColor {
    return [UIColor colorWithRed:0.95 green:0.58 blue:0.10 alpha:1.0];
}

- (UIColor *)ringUrgentColor {
    return [UIColor colorWithRed:0.94 green:0.20 blue:0.20 alpha:1.0];
}

#pragma mark - Dynamic Graphics

- (UIImage *)linenPatternImage {
    static UIImage *sLinen = nil;
    if (sLinen) return sLinen;
    
    CGSize size = CGSizeMake(4, 4);
    UIGraphicsBeginImageContextWithOptions(size, YES, 0.0);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    
    CGContextSetFillColorWithColor(ctx, [UIColor colorWithRed:0.88 green:0.89 blue:0.91 alpha:1.0].CGColor);
    CGContextFillRect(ctx, CGRectMake(0, 0, 4, 4));
    
    CGContextSetFillColorWithColor(ctx, [UIColor colorWithRed:0.84 green:0.85 blue:0.87 alpha:1.0].CGColor);
    CGContextFillRect(ctx, CGRectMake(0, 0, 2, 2));
    CGContextFillRect(ctx, CGRectMake(2, 2, 2, 2));
    
    sLinen = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return sLinen;
}

- (UIImage *)navigationBarBackgroundImage {
    CGSize size = CGSizeMake(320, 44);
    UIGraphicsBeginImageContextWithOptions(size, NO, 0.0);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    
    UIColor *topColor;
    UIColor *botColor;
    if (self.isDark) {
        topColor = [UIColor colorWithRed:0.16 green:0.18 blue:0.24 alpha:1.0];
        botColor = [UIColor colorWithRed:0.09 green:0.11 blue:0.15 alpha:1.0];
    } else {
        topColor = [UIColor colorWithRed:0.28 green:0.42 blue:0.60 alpha:1.0];
        botColor = [UIColor colorWithRed:0.16 green:0.28 blue:0.44 alpha:1.0];
    }
    
    CGColorSpaceRef colorSpace = CGColorSpaceCreateDeviceRGB();
    NSArray *colors = @[(id)topColor.CGColor, (id)botColor.CGColor];
    CGFloat locations[] = {0.0f, 1.0f};
    CGGradientRef gradient = CGGradientCreateWithColors(colorSpace, (__bridge CFArrayRef)colors, locations);
    
    CGContextDrawLinearGradient(ctx, gradient, CGPointMake(0, 0), CGPointMake(0, size.height), 0);
    CGGradientRelease(gradient);
    CGColorSpaceRelease(colorSpace);
    
    // 1px top highlight
    CGContextSetStrokeColorWithColor(ctx, [UIColor colorWithWhite:1.0 alpha:0.25].CGColor);
    CGContextSetLineWidth(ctx, 1.0);
    CGContextMoveToPoint(ctx, 0, 0.5);
    CGContextAddLineToPoint(ctx, size.width, 0.5);
    CGContextStrokePath(ctx);
    
    // 1px bottom dark shadow rim
    CGContextSetStrokeColorWithColor(ctx, [UIColor colorWithWhite:0.0 alpha:0.6].CGColor);
    CGContextMoveToPoint(ctx, 0, size.height - 0.5);
    CGContextAddLineToPoint(ctx, size.width, size.height - 0.5);
    CGContextStrokePath(ctx);
    
    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return [img resizableImageWithCapInsets:UIEdgeInsetsMake(0, 0, 0, 0)];
}

- (UIButton *)glossyButtonWithTitle:(NSString *)title
                              color:(UIColor *)baseColor
                              frame:(CGRect)frame
                             target:(id)target
                             action:(SEL)action {
    UIButton *button = [UIButton buttonWithType:UIButtonTypeCustom];
    button.frame = frame;
    
    UIImage *normalBg = [self buttonImageWithColor:baseColor highlighted:NO];
    UIImage *highlightedBg = [self buttonImageWithColor:baseColor highlighted:YES];
    
    [button setBackgroundImage:normalBg forState:UIControlStateNormal];
    [button setBackgroundImage:highlightedBg forState:UIControlStateHighlighted];
    
    [button setTitle:title forState:UIControlStateNormal];
    [button setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    button.titleLabel.font = [UIFont boldSystemFontOfSize:14.0f];
    button.titleLabel.shadowColor = [UIColor colorWithWhite:0.0 alpha:0.5];
    button.titleLabel.shadowOffset = CGSizeMake(0, -1);
    
    if (target && action) {
        [button addTarget:target action:action forControlEvents:UIControlEventTouchUpInside];
    }
    
    return button;
}

- (UIImage *)buttonImageWithColor:(UIColor *)baseColor highlighted:(BOOL)highlighted {
    CGSize size = CGSizeMake(30, 36);
    CGFloat radius = 6.0f;
    
    UIGraphicsBeginImageContextWithOptions(size, NO, 0.0);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    
    CGRect rect = CGRectMake(0, 0, size.width, size.height);
    UIBezierPath *path = [UIBezierPath bezierPathWithRoundedRect:rect cornerRadius:radius];
    [path addClip];
    
    CGFloat r, g, b, a;
    if (![baseColor getRed:&r green:&g blue:&b alpha:&a]) {
        r = 0.25f; g = 0.35f; b = 0.5f; a = 1.0f;
    }
    
    if (highlighted) {
        r *= 0.75f; g *= 0.75f; b *= 0.75f;
    }
    
    UIColor *topColor = [UIColor colorWithRed:MIN(1.0f, r + 0.16f) green:MIN(1.0f, g + 0.16f) blue:MIN(1.0f, b + 0.16f) alpha:1.0f];
    UIColor *midColor = [UIColor colorWithRed:r green:g blue:b alpha:1.0f];
    UIColor *bottomColor = [UIColor colorWithRed:MAX(0.0f, r - 0.16f) green:MAX(0.0f, g - 0.16f) blue:MAX(0.0f, b - 0.16f) alpha:1.0f];
    
    CGColorSpaceRef colorSpace = CGColorSpaceCreateDeviceRGB();
    NSArray *colors = @[(id)topColor.CGColor, (id)midColor.CGColor, (id)bottomColor.CGColor];
    CGFloat locations[] = {0.0f, 0.48f, 1.0f};
    CGGradientRef gradient = CGGradientCreateWithColors(colorSpace, (__bridge CFArrayRef)colors, locations);
    
    CGContextDrawLinearGradient(ctx, gradient, CGPointMake(0, 0), CGPointMake(0, size.height), 0);
    CGGradientRelease(gradient);
    CGColorSpaceRelease(colorSpace);
    
    // Top inner shine highlight
    CGContextSetStrokeColorWithColor(ctx, [UIColor colorWithWhite:1.0 alpha:0.35].CGColor);
    CGContextSetLineWidth(ctx, 1.0);
    CGContextMoveToPoint(ctx, radius, 1.0);
    CGContextAddLineToPoint(ctx, size.width - radius, 1.0);
    CGContextStrokePath(ctx);
    
    // Outer border
    CGContextSetStrokeColorWithColor(ctx, [UIColor colorWithWhite:0.0 alpha:0.35].CGColor);
    CGContextSetLineWidth(ctx, 1.0);
    UIBezierPath *borderPath = [UIBezierPath bezierPathWithRoundedRect:CGRectInset(rect, 0.5, 0.5) cornerRadius:radius];
    [borderPath stroke];
    
    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    
    return [img stretchableImageWithLeftCapWidth:12 topCapHeight:16];
}

@end
