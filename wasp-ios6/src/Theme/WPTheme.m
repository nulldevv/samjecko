// WPTheme.m - Skeuomorphic iOS 6 theme and procedural graphics for Wasp.
#import "WPTheme.h"
#import <QuartzCore/QuartzCore.h>

@implementation WPTheme

+ (UIColor *)amberColor
{
    return [UIColor colorWithRed:245.0f / 255.0f green:158.0f / 255.0f blue:11.0f / 255.0f alpha:1.0f];
}

+ (UIColor *)amberLightColor
{
    return [UIColor colorWithRed:251.0f / 255.0f green:191.0f / 255.0f blue:36.0f / 255.0f alpha:1.0f];
}

+ (UIColor *)amberDarkColor
{
    return [UIColor colorWithRed:180.0f / 255.0f green:83.0f / 255.0f blue:9.0f / 255.0f alpha:1.0f];
}

+ (UIColor *)charcoalColor
{
    return [UIColor colorWithRed:20.0f / 255.0f green:20.0f / 255.0f blue:22.0f / 255.0f alpha:1.0f];
}

+ (UIColor *)cardBackgroundColor
{
    return [UIColor colorWithRed:32.0f / 255.0f green:32.0f / 255.0f blue:36.0f / 255.0f alpha:1.0f];
}

+ (UIColor *)textPrimaryColor
{
    return [UIColor whiteColor];
}

+ (UIColor *)textSecondaryColor
{
    return [UIColor colorWithRed:161.0f / 255.0f green:161.0f / 255.0f blue:170.0f / 255.0f alpha:1.0f];
}

+ (UIColor *)separatorColor
{
    return [UIColor colorWithRed:45.0f / 255.0f green:45.0f / 255.0f blue:50.0f / 255.0f alpha:1.0f];
}

+ (UIImage *)navigationBarBackgroundImage
{
    CGFloat w = 4.0;
    CGFloat h = 44.0;
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(w, h), YES, 0.0);
    CGContextRef ctx = UIGraphicsGetCurrentContext();

    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGFloat components[8] = {
        0.18f, 0.18f, 0.20f, 1.0f, // Top glossy graphite
        0.08f, 0.08f, 0.09f, 1.0f  // Bottom deep obsidian
    };
    CGFloat locations[2] = {0.0f, 1.0f};
    CGGradientRef grad = CGGradientCreateWithColorComponents(cs, components, locations, 2);
    CGContextDrawLinearGradient(ctx, grad, CGPointMake(0, 0), CGPointMake(0, h), 0);
    CGGradientRelease(grad);
    CGColorSpaceRelease(cs);

    // 1px top highlight
    CGContextSetRGBFillColor(ctx, 1.0, 1.0, 1.0, 0.25);
    CGContextFillRect(ctx, CGRectMake(0, 0, w, 1));

    // 1px bottom amber accent line
    CGContextSetRGBFillColor(ctx, 0.96, 0.62, 0.04, 0.85);
    CGContextFillRect(ctx, CGRectMake(0, h - 1, w, 1));

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return [img resizableImageWithCapInsets:UIEdgeInsetsMake(0, 1, 0, 1)];
}

+ (UIImage *)tabBarBackgroundImage
{
    CGFloat w = 4.0;
    CGFloat h = 49.0;
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(w, h), YES, 0.0);
    CGContextRef ctx = UIGraphicsGetCurrentContext();

    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGFloat components[8] = {
        0.14f, 0.14f, 0.16f, 1.0f, // Top dark slate
        0.06f, 0.06f, 0.07f, 1.0f  // Bottom midnight black
    };
    CGFloat locations[2] = {0.0f, 1.0f};
    CGGradientRef grad = CGGradientCreateWithColorComponents(cs, components, locations, 2);
    CGContextDrawLinearGradient(ctx, grad, CGPointMake(0, 0), CGPointMake(0, h), 0);
    CGGradientRelease(grad);
    CGColorSpaceRelease(cs);

    // 1px top highlight
    CGContextSetRGBFillColor(ctx, 1.0, 1.0, 1.0, 0.20);
    CGContextFillRect(ctx, CGRectMake(0, 0, w, 1));

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return [img resizableImageWithCapInsets:UIEdgeInsetsMake(0, 1, 0, 1)];
}

+ (UIImage *)texturedBackgroundImageWithSize:(CGSize)size
{
    CGFloat w = size.width > 0 ? size.width : 320.0;
    CGFloat h = size.height > 0 ? size.height : 480.0;
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(w, h), YES, 0.0);
    CGContextRef ctx = UIGraphicsGetCurrentContext();

    // Dark charcoal base gradient
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGFloat components[8] = {
        0.12f, 0.12f, 0.13f, 1.0f,
        0.07f, 0.07f, 0.08f, 1.0f
    };
    CGFloat locations[2] = {0.0f, 1.0f};
    CGGradientRef grad = CGGradientCreateWithColorComponents(cs, components, locations, 2);
    CGContextDrawLinearGradient(ctx, grad, CGPointMake(0, 0), CGPointMake(0, h), 0);
    CGGradientRelease(grad);
    CGColorSpaceRelease(cs);

    // Subtle 2x2 linen micro-pattern
    CGContextSetRGBFillColor(ctx, 1.0, 1.0, 1.0, 0.015);
    for (int y = 0; y < (int)h; y += 4) {
        for (int x = 0; x < (int)w; x += 4) {
            CGContextFillRect(ctx, CGRectMake(x, y, 2, 2));
            CGContextFillRect(ctx, CGRectMake(x + 2, y + 2, 2, 2));
        }
    }

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

+ (UIImage *)glossyButtonWithColor:(UIColor *)tint height:(CGFloat)height cornerRadius:(CGFloat)radius
{
    CGFloat w = radius * 2.0 + 16.0;
    CGFloat h = height;
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(w, h), NO, 0.0);
    CGContextRef ctx = UIGraphicsGetCurrentContext();

    CGRect rect = CGRectMake(0, 0, w, h);
    UIBezierPath *path = [UIBezierPath bezierPathWithRoundedRect:rect cornerRadius:radius];
    [path addClip];

    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    const CGFloat *c = CGColorGetComponents(tint.CGColor);
    CGFloat r = c[0], g = c[1], b = c[2];

    CGFloat comp[8] = {
        (CGFloat)fmin(1.0, r * 1.25), (CGFloat)fmin(1.0, g * 1.25), (CGFloat)fmin(1.0, b * 1.25), 1.0f,
        (CGFloat)(r * 0.70), (CGFloat)(g * 0.70), (CGFloat)(b * 0.70), 1.0f
    };
    CGFloat loc[2] = {0.0f, 1.0f};
    CGGradientRef grad = CGGradientCreateWithColorComponents(cs, comp, loc, 2);
    CGContextDrawLinearGradient(ctx, grad, CGPointMake(0, 0), CGPointMake(0, h), 0);
    CGGradientRelease(grad);

    // Top half gloss
    CGRect glossRect = CGRectMake(0, 0, w, h * 0.50);
    CGFloat glossComp[8] = {
        1.0f, 1.0f, 1.0f, 0.40f,
        1.0f, 1.0f, 1.0f, 0.08f
    };
    CGGradientRef glossGrad = CGGradientCreateWithColorComponents(cs, glossComp, loc, 2);
    CGContextDrawLinearGradient(ctx, glossGrad, CGPointMake(0, 0), CGPointMake(0, h * 0.50), 0);
    CGGradientRelease(glossGrad);
    CGColorSpaceRelease(cs);

    // Inner 1px top highlight
    UIBezierPath *strokePath = [UIBezierPath bezierPathWithRoundedRect:CGRectInset(rect, 0.5, 0.5) cornerRadius:radius];
    CGContextSetRGBStrokeColor(ctx, 1.0, 1.0, 1.0, 0.35);
    CGContextSetLineWidth(ctx, 1.0);
    [strokePath stroke];

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return [img resizableImageWithCapInsets:UIEdgeInsetsMake(radius, radius, radius, radius)];
}

+ (UIImage *)metallicSliderThumb
{
    CGFloat d = 24.0;
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(d, d), NO, 0.0);
    CGContextRef ctx = UIGraphicsGetCurrentContext();

    // Outer drop shadow
    CGContextSetShadowWithColor(ctx, CGSizeMake(0, 1.5), 2.5, [UIColor colorWithWhite:0.0 alpha:0.45].CGColor);

    // Aluminum body circle
    CGRect circle = CGRectMake(2, 2, d - 4, d - 4);
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGFloat comp[8] = {
        0.95f, 0.95f, 0.97f, 1.0f, // Top metallic silver
        0.70f, 0.70f, 0.73f, 1.0f  // Bottom darker steel
    };
    CGFloat loc[2] = {0.0f, 1.0f};
    CGGradientRef grad = CGGradientCreateWithColorComponents(cs, comp, loc, 2);
    UIBezierPath *path = [UIBezierPath bezierPathWithOvalInRect:circle];
    [path addClip];
    CGContextDrawLinearGradient(ctx, grad, CGPointMake(0, 2), CGPointMake(0, d - 2), 0);
    CGGradientRelease(grad);

    // Concentric metallic ridge
    CGContextSetRGBStrokeColor(ctx, 0.4, 0.4, 0.42, 0.5);
    CGContextSetLineWidth(ctx, 1.0);
    CGContextStrokeEllipseInRect(ctx, CGRectInset(circle, 3.5, 3.5));

    // Center amber pip dot
    CGContextSetRGBFillColor(ctx, 0.96, 0.62, 0.04, 1.0);
    CGContextFillEllipseInRect(ctx, CGRectMake(d / 2.0 - 2.5, d / 2.0 - 2.5, 5, 5));

    CGColorSpaceRelease(cs);
    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

+ (UIImage *)sliderTrackMinimum
{
    CGFloat h = 8.0;
    CGFloat w = 16.0;
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(w, h), NO, 0.0);
    CGContextRef ctx = UIGraphicsGetCurrentContext();

    UIBezierPath *path = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(0, 0, w, h) cornerRadius:4.0];
    [path addClip];

    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGFloat comp[8] = {
        0.98f, 0.75f, 0.14f, 1.0f, // Bright amber top
        0.85f, 0.42f, 0.02f, 1.0f  // Deep amber bottom
    };
    CGFloat loc[2] = {0.0f, 1.0f};
    CGGradientRef grad = CGGradientCreateWithColorComponents(cs, comp, loc, 2);
    CGContextDrawLinearGradient(ctx, grad, CGPointMake(0, 0), CGPointMake(0, h), 0);
    CGGradientRelease(grad);
    CGColorSpaceRelease(cs);

    // Inner shadow line at the top
    CGContextSetRGBFillColor(ctx, 0.0, 0.0, 0.0, 0.25);
    CGContextFillRect(ctx, CGRectMake(0, 0, w, 1));

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return [img resizableImageWithCapInsets:UIEdgeInsetsMake(0, 5, 0, 5)];
}

+ (UIImage *)sliderTrackMaximum
{
    CGFloat h = 8.0;
    CGFloat w = 16.0;
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(w, h), NO, 0.0);
    CGContextRef ctx = UIGraphicsGetCurrentContext();

    UIBezierPath *path = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(0, 0, w, h) cornerRadius:4.0];
    [path addClip];

    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGFloat comp[8] = {
        0.07f, 0.07f, 0.08f, 1.0f, // Deep inset groove top
        0.16f, 0.16f, 0.18f, 1.0f  // Inset groove bottom
    };
    CGFloat loc[2] = {0.0f, 1.0f};
    CGGradientRef grad = CGGradientCreateWithColorComponents(cs, comp, loc, 2);
    CGContextDrawLinearGradient(ctx, grad, CGPointMake(0, 0), CGPointMake(0, h), 0);
    CGGradientRelease(grad);
    CGColorSpaceRelease(cs);

    // 1px bottom highlight
    CGContextSetRGBFillColor(ctx, 1.0, 1.0, 1.0, 0.12);
    CGContextFillRect(ctx, CGRectMake(0, h - 1, w, 1));

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return [img resizableImageWithCapInsets:UIEdgeInsetsMake(0, 5, 0, 5)];
}

+ (UIImage *)starImageFilled:(BOOL)filled
{
    CGFloat s = 24.0;
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(s, s), NO, 0.0);
    CGContextRef ctx = UIGraphicsGetCurrentContext();

    CGPoint center = CGPointMake(s / 2.0, s / 2.0);
    CGFloat rOuter = s * 0.44;
    CGFloat rInner = rOuter * 0.42;

    UIBezierPath *star = [UIBezierPath bezierPath];
    for (int i = 0; i < 10; i++) {
        CGFloat angle = -M_PI_2 + i * (M_PI / 5.0);
        CGFloat r = (i % 2 == 0) ? rOuter : rInner;
        CGPoint p = CGPointMake(center.x + r * cosf(angle), center.y + r * sinf(angle));
        if (i == 0) [star moveToPoint:p];
        else [star addLineToPoint:p];
    }
    [star closePath];

    if (filled) {
        [star addClip];
        CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
        CGFloat comp[8] = {
            1.0f, 0.85f, 0.20f, 1.0f, // Gold top
            0.92f, 0.58f, 0.05f, 1.0f  // Amber bottom
        };
        CGFloat loc[2] = {0.0f, 1.0f};
        CGGradientRef grad = CGGradientCreateWithColorComponents(cs, comp, loc, 2);
        CGContextDrawLinearGradient(ctx, grad, CGPointMake(0, center.y - rOuter), CGPointMake(0, center.y + rOuter), 0);
        CGGradientRelease(grad);
        CGColorSpaceRelease(cs);

        CGContextSetRGBStrokeColor(ctx, 0.65, 0.35, 0.02, 1.0);
        CGContextSetLineWidth(ctx, 1.0);
        [star stroke];
    } else {
        CGContextSetRGBStrokeColor(ctx, 0.45, 0.45, 0.50, 0.7);
        CGContextSetLineWidth(ctx, 1.5);
        [star stroke];
    }

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

+ (UIImage *)playbackButtonWithSymbol:(NSString *)symbol size:(CGSize)size highlighted:(BOOL)highlighted
{
    CGFloat w = size.width;
    CGFloat h = size.height;
    UIGraphicsBeginImageContextWithOptions(size, NO, 0.0);
    CGContextRef ctx = UIGraphicsGetCurrentContext();

    CGRect circleRect = CGRectInset(CGRectMake(0, 0, w, h), 2, 2);
    UIBezierPath *path = [UIBezierPath bezierPathWithOvalInRect:circleRect];
    [path addClip];

    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGFloat compNormal[8] = {
        0.30f, 0.30f, 0.33f, 1.0f, // Top brushed metal
        0.16f, 0.16f, 0.18f, 1.0f  // Bottom darker metal
    };
    CGFloat compHigh[8] = {
        0.14f, 0.14f, 0.16f, 1.0f,
        0.24f, 0.24f, 0.27f, 1.0f
    };
    CGFloat loc[2] = {0.0f, 1.0f};
    CGGradientRef grad = CGGradientCreateWithColorComponents(cs, highlighted ? compHigh : compNormal, loc, 2);
    CGContextDrawLinearGradient(ctx, grad, CGPointMake(0, 2), CGPointMake(0, h - 2), 0);
    CGGradientRelease(grad);

    // Subtle gloss in top half
    CGRect glossRect = CGRectMake(2, 2, w - 4, (h - 4) * 0.48);
    CGFloat glossComp[8] = { 1.0f, 1.0f, 1.0f, 0.25f, 1.0f, 1.0f, 1.0f, 0.03f };
    CGGradientRef glossGrad = CGGradientCreateWithColorComponents(cs, glossComp, loc, 2);
    CGContextDrawLinearGradient(ctx, glossGrad, CGPointMake(0, 2), CGPointMake(0, h * 0.48), 0);
    CGGradientRelease(glossGrad);
    CGColorSpaceRelease(cs);

    // Bezel stroke
    CGContextSetRGBStrokeColor(ctx, 1.0, 1.0, 1.0, 0.22);
    CGContextSetLineWidth(ctx, 1.0);
    [path stroke];

    // Symbol drawing
    CGPoint center = CGPointMake(w / 2.0, h / 2.0);
    CGContextSetRGBFillColor(ctx, 1.0, 1.0, 1.0, highlighted ? 0.75 : 0.95);

    if ([symbol isEqualToString:@"play"]) {
        CGFloat pw = w * 0.34;
        CGFloat ph = h * 0.38;
        CGPoint p1 = CGPointMake(center.x - pw * 0.40, center.y - ph * 0.50);
        CGPoint p2 = CGPointMake(center.x + pw * 0.60, center.y);
        CGPoint p3 = CGPointMake(center.x - pw * 0.40, center.y + ph * 0.50);
        UIBezierPath *poly = [UIBezierPath bezierPath];
        [poly moveToPoint:p1];
        [poly addLineToPoint:p2];
        [poly addLineToPoint:p3];
        [poly closePath];
        [poly fill];
    } else if ([symbol isEqualToString:@"pause"]) {
        CGFloat barW = w * 0.09;
        CGFloat barH = h * 0.36;
        CGFloat gap = w * 0.08;
        CGContextFillRect(ctx, CGRectMake(center.x - gap / 2.0 - barW, center.y - barH / 2.0, barW, barH));
        CGContextFillRect(ctx, CGRectMake(center.x + gap / 2.0, center.y - barH / 2.0, barW, barH));
    } else if ([symbol isEqualToString:@"next"]) {
        CGFloat pw = w * 0.22;
        CGFloat ph = h * 0.30;
        // First triangle
        UIBezierPath *t1 = [UIBezierPath bezierPath];
        [t1 moveToPoint:CGPointMake(center.x - pw, center.y - ph / 2.0)];
        [t1 addLineToPoint:CGPointMake(center.x, center.y)];
        [t1 addLineToPoint:CGPointMake(center.x - pw, center.y + ph / 2.0)];
        [t1 closePath];
        [t1 fill];
        // Second triangle
        UIBezierPath *t2 = [UIBezierPath bezierPath];
        [t2 moveToPoint:CGPointMake(center.x, center.y - ph / 2.0)];
        [t2 addLineToPoint:CGPointMake(center.x + pw, center.y)];
        [t2 addLineToPoint:CGPointMake(center.x, center.y + ph / 2.0)];
        [t2 closePath];
        [t2 fill];
        // Stop bar
        CGContextFillRect(ctx, CGRectMake(center.x + pw + 1, center.y - ph / 2.0, 3, ph));
    } else if ([symbol isEqualToString:@"prev"]) {
        CGFloat pw = w * 0.22;
        CGFloat ph = h * 0.30;
        // Stop bar
        CGContextFillRect(ctx, CGRectMake(center.x - pw - 4, center.y - ph / 2.0, 3, ph));
        // First triangle
        UIBezierPath *t1 = [UIBezierPath bezierPath];
        [t1 moveToPoint:CGPointMake(center.x, center.y - ph / 2.0)];
        [t1 addLineToPoint:CGPointMake(center.x - pw, center.y)];
        [t1 addLineToPoint:CGPointMake(center.x, center.y + ph / 2.0)];
        [t1 closePath];
        [t1 fill];
        // Second triangle
        UIBezierPath *t2 = [UIBezierPath bezierPath];
        [t2 moveToPoint:CGPointMake(center.x + pw, center.y - ph / 2.0)];
        [t2 addLineToPoint:CGPointMake(center.x, center.y)];
        [t2 addLineToPoint:CGPointMake(center.x + pw, center.y + ph / 2.0)];
        [t2 closePath];
        [t2 fill];
    }

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

+ (void)applySkeuomorphicShadowToView:(UIView *)view
{
    view.layer.shadowColor = [UIColor blackColor].CGColor;
    view.layer.shadowOpacity = 0.45f;
    view.layer.shadowOffset = CGSizeMake(0, 2);
    view.layer.shadowRadius = 4.0f;
}

+ (void)applyAlbumArtFrameToView:(UIView *)view
{
    view.layer.cornerRadius = 4.0f;
    view.layer.borderColor = [UIColor colorWithWhite:0.25f alpha:0.8f].CGColor;
    view.layer.borderWidth = 1.5f;
    view.layer.shadowColor = [UIColor blackColor].CGColor;
    view.layer.shadowOpacity = 0.65f;
    view.layer.shadowOffset = CGSizeMake(0, 4);
    view.layer.shadowRadius = 8.0f;
}

@end
