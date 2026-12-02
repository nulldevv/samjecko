#import "OGTheme.h"
#import "OGCommon.h"
#import "OGGeohash.h"
#import "TNSettings.h"
#import "TNUtils.h"
#import <QuartzCore/QuartzCore.h>

@implementation OGTheme

+ (UIColor *)obsidianBg       { return [UIColor colorWithRed:0.071f green:0.071f blue:0.082f alpha:1.0f]; } // #121215
+ (UIColor *)elevatedBg       { return [UIColor colorWithRed:0.106f green:0.110f blue:0.133f alpha:1.0f]; } // #1B1C22
+ (UIColor *)cardBg           { return [UIColor colorWithRed:0.137f green:0.141f blue:0.173f alpha:1.0f]; } // #23242C
+ (UIColor *)hairline         { return [UIColor colorWithRed:0.184f green:0.192f blue:0.231f alpha:1.0f]; } // #2F313B
+ (UIColor *)gold             { return [UIColor colorWithRed:1.000f green:0.702f blue:0.000f alpha:1.0f]; } // #FFB300
+ (UIColor *)goldLight        { return [UIColor colorWithRed:1.000f green:0.820f blue:0.400f alpha:1.0f]; } // #FFD166
+ (UIColor *)goldDark         { return [UIColor colorWithRed:0.710f green:0.467f blue:0.000f alpha:1.0f]; } // #B57700
+ (UIColor *)textPrimary      { return [UIColor colorWithRed:0.961f green:0.961f blue:0.969f alpha:1.0f]; } // #F5F5F7
+ (UIColor *)textSecondary    { return [UIColor colorWithRed:0.635f green:0.651f blue:0.702f alpha:1.0f]; } // #A2A6B3
+ (UIColor *)onlineGreen      { return [UIColor colorWithRed:0.180f green:0.898f blue:0.447f alpha:1.0f]; } // #2EE572
+ (UIColor *)dangerRed        { return [UIColor colorWithRed:0.898f green:0.282f blue:0.302f alpha:1.0f]; } // #E5484D
+ (UIColor *)outgoingBubbleBg { return [UIColor colorWithRed:0.835f green:0.580f blue:0.039f alpha:1.0f]; } // #D5940A
+ (UIColor *)incomingBubbleBg { return [UIColor colorWithRed:0.165f green:0.173f blue:0.212f alpha:1.0f]; } // #2A2C36

+ (UIImage *)stretchImage:(UIImage *)img capInsets:(UIEdgeInsets)insets
{
    if ([img respondsToSelector:@selector(resizableImageWithCapInsets:)]) {
        return [img resizableImageWithCapInsets:insets];
    }
    return [img stretchableImageWithLeftCapWidth:(NSInteger)insets.left topCapHeight:(NSInteger)insets.top];
}

+ (UIImage *)navBarBackgroundForHeight:(CGFloat)height
{
    CGSize sz = CGSizeMake(4, height);
    UIGraphicsBeginImageContextWithOptions(sz, YES, 0.0f);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();

    // Classic iOS 6 skeuomorphic dual-zone chrome gloss (dark obsidian brushed steel)
    CGFloat topComps[8] = {
        0.220f, 0.227f, 0.267f, 1.0f,
        0.137f, 0.141f, 0.173f, 1.0f
    };
    CGGradientRef topGrad = CGGradientCreateWithColorComponents(cs, topComps, NULL, 2);
    CGContextSaveGState(ctx);
    CGContextClipToRect(ctx, CGRectMake(0, 0, sz.width, height * 0.5f));
    CGContextDrawLinearGradient(ctx, topGrad, CGPointZero, CGPointMake(0, height * 0.5f), 0);
    CGContextRestoreGState(ctx);
    CGGradientRelease(topGrad);

    CGFloat botComps[8] = {
        0.106f, 0.110f, 0.137f, 1.0f,
        0.075f, 0.078f, 0.094f, 1.0f
    };
    CGGradientRef botGrad = CGGradientCreateWithColorComponents(cs, botComps, NULL, 2);
    CGContextSaveGState(ctx);
    CGContextClipToRect(ctx, CGRectMake(0, height * 0.5f, sz.width, height * 0.5f));
    CGContextDrawLinearGradient(ctx, botGrad, CGPointMake(0, height * 0.5f), CGPointMake(0, height), 0);
    CGContextRestoreGState(ctx);
    CGGradientRelease(botGrad);

    // 1px specular top highlight + 1px dark amber-tinted bottom bezel
    CGContextSetRGBFillColor(ctx, 1, 1, 1, 0.12f);
    CGContextFillRect(ctx, CGRectMake(0, 0, sz.width, 1));
    CGContextSetRGBFillColor(ctx, 0.58f, 0.42f, 0.06f, 0.45f);
    CGContextFillRect(ctx, CGRectMake(0, height - 1.0f, sz.width, 1));

    CGColorSpaceRelease(cs);
    UIImage *out = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return [self stretchImage:out capInsets:UIEdgeInsetsMake(2, 1, 2, 1)];
}

+ (UIImage *)tabBarBackground
{
    static UIImage *cached;
    if (cached) return cached;
    CGSize sz = CGSizeMake(4, 49);
    UIGraphicsBeginImageContextWithOptions(sz, YES, 0.0f);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGFloat comps[8] = {
        0.137f, 0.141f, 0.169f, 1.0f,
        0.063f, 0.063f, 0.078f, 1.0f
    };
    CGGradientRef grad = CGGradientCreateWithColorComponents(cs, comps, NULL, 2);
    CGContextDrawLinearGradient(ctx, grad, CGPointZero, CGPointMake(0, 49), 0);
    CGGradientRelease(grad);
    CGColorSpaceRelease(cs);

    CGContextSetRGBFillColor(ctx, 1, 1, 1, 0.10f);
    CGContextFillRect(ctx, CGRectMake(0, 1, 4, 1));
    CGContextSetRGBFillColor(ctx, 0.58f, 0.42f, 0.06f, 0.35f);
    CGContextFillRect(ctx, CGRectMake(0, 0, 4, 1));

    UIImage *out = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    cached = [self stretchImage:out capInsets:UIEdgeInsetsMake(3, 1, 3, 1)];
    return cached;
}

+ (UIImage *)glossyButtonImageTop:(UIColor *)top bottom:(UIColor *)bottom border:(UIColor *)border highlight:(CGFloat)specAlpha
{
    CGSize sz = CGSizeMake(24, 42);
    UIGraphicsBeginImageContextWithOptions(sz, NO, 0.0f);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    CGRect r = CGRectMake(0.5f, 0.5f, sz.width - 1.0f, sz.height - 1.0f);
    UIBezierPath *path = [UIBezierPath bezierPathWithRoundedRect:r cornerRadius:8.0f];

    CGContextSaveGState(ctx);
    [path addClip];
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGFloat tr = 0, tg = 0, tb = 0, ta = 1, br = 0, bg = 0, bb = 0, ba = 1;
    [top getRed:&tr green:&tg blue:&tb alpha:&ta];
    [bottom getRed:&br green:&bg blue:&bb alpha:&ba];
    CGFloat comps[8] = { tr, tg, tb, ta, br, bg, bb, ba };
    CGGradientRef grad = CGGradientCreateWithColorComponents(cs, comps, NULL, 2);
    CGContextDrawLinearGradient(ctx, grad, CGPointZero, CGPointMake(0, sz.height), 0);
    CGGradientRelease(grad);
    CGColorSpaceRelease(cs);

    // Classic iOS 6 glossy upper reflection
    CGContextSetRGBFillColor(ctx, 1, 1, 1, specAlpha);
    CGContextFillRect(ctx, CGRectMake(0, 0, sz.width, sz.height * 0.45f));
    CGContextRestoreGState(ctx);

    [border setStroke];
    path.lineWidth = 1.0f;
    [path stroke];

    UIImage *out = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return [self stretchImage:out capInsets:UIEdgeInsetsMake(10, 10, 10, 10)];
}

+ (UIImage *)goldButtonBackground
{
    static UIImage *cached;
    if (!cached) {
        cached = [self glossyButtonImageTop:[UIColor colorWithRed:1.00f green:0.78f blue:0.18f alpha:1.0f]
                                     bottom:[UIColor colorWithRed:0.84f green:0.55f blue:0.00f alpha:1.0f]
                                     border:[UIColor colorWithRed:0.58f green:0.38f blue:0.00f alpha:1.0f]
                                  highlight:0.20f];
    }
    return cached;
}

+ (UIImage *)darkButtonBackground
{
    static UIImage *cached;
    if (!cached) {
        cached = [self glossyButtonImageTop:[UIColor colorWithRed:0.20f green:0.21f blue:0.26f alpha:1.0f]
                                     bottom:[UIColor colorWithRed:0.11f green:0.12f blue:0.15f alpha:1.0f]
                                     border:[UIColor colorWithRed:0.30f green:0.31f blue:0.38f alpha:1.0f]
                                  highlight:0.08f];
    }
    return cached;
}

+ (UIImage *)tilePlaceholderImage
{
    static UIImage *cached;
    if (cached) return cached;
    CGSize sz = CGSizeMake(120, 120);
    UIGraphicsBeginImageContextWithOptions(sz, YES, 1.0f);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    [[self cardBg] setFill];
    CGContextFillRect(ctx, CGRectMake(0, 0, 120, 120));

    CGContextSetRGBFillColor(ctx, 1, 0.702f, 0, 0.08f);
    CGContextFillEllipseInRect(ctx, CGRectMake(42, 28, 36, 36));
    CGContextFillEllipseInRect(ctx, CGRectMake(26, 70, 68, 44));
    cached = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return cached;
}

+ (UIImage *)glossyBadgeImageWithColor:(UIColor *)color
{
    CGSize sz = CGSizeMake(22, 22);
    UIGraphicsBeginImageContextWithOptions(sz, NO, 0.0f);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    UIBezierPath *p = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(1, 1, 20, 20) cornerRadius:10.0f];
    [color setFill];
    [p fill];
    CGContextSetRGBStrokeColor(ctx, 1, 1, 1, 0.7f);
    p.lineWidth = 1.0f;
    [p stroke];
    UIImage *out = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return [self stretchImage:out capInsets:UIEdgeInsetsMake(10, 10, 10, 10)];
}

+ (void)applyGlobalAppearance
{
    UINavigationBar *navApp = [UINavigationBar appearance];
    [navApp setBackgroundImage:[self navBarBackgroundForHeight:44.0f] forBarMetrics:UIBarMetricsDefault];
    [navApp setBackgroundImage:[self navBarBackgroundForHeight:32.0f] forBarMetrics:UIBarMetricsLandscapePhone];
    [navApp setTitleTextAttributes:@{
        UITextAttributeTextColor: [self goldLight],
        UITextAttributeTextShadowColor: [UIColor blackColor],
        UITextAttributeTextShadowOffset: [NSValue valueWithUIOffset:UIOffsetMake(0, -1)],
        UITextAttributeFont: [UIFont boldSystemFontOfSize:18.0f]
    }];

    if ([navApp respondsToSelector:@selector(setBarTintColor:)]) {
        // iOS 7+
        [navApp setTintColor:[self gold]];
    } else {
        // iOS 5/6
        [navApp setTintColor:[UIColor colorWithRed:0.15f green:0.16f blue:0.20f alpha:1.0f]];
    }

    UIBarButtonItem *bbi = [UIBarButtonItem appearance];
    [bbi setTitleTextAttributes:@{
        UITextAttributeTextColor: [self gold],
        UITextAttributeTextShadowColor: [UIColor blackColor],
        UITextAttributeTextShadowOffset: [NSValue valueWithUIOffset:UIOffsetMake(0, -1)]
    } forState:UIControlStateNormal];

    UITabBar *tabApp = [UITabBar appearance];
    [tabApp setBackgroundImage:[self tabBarBackground]];
    if ([tabApp respondsToSelector:@selector(setSelectedImageTintColor:)]) {
        [tabApp setSelectedImageTintColor:[self gold]];
    }
    [tabApp setTintColor:[self gold]];
}

+ (void)styleNavigationController:(UINavigationController *)nav
{
    if (!nav) return;
    nav.navigationBar.barStyle = UIBarStyleBlack;
    if ([nav.navigationBar respondsToSelector:@selector(setTranslucent:)]) {
        nav.navigationBar.translucent = NO;
    }
}

+ (void)styleTableView:(UITableView *)tableView
{
    tableView.backgroundColor = [self obsidianBg];
    tableView.backgroundView = nil;
    tableView.separatorColor = [self hairline];
    if ([tableView respondsToSelector:@selector(setSeparatorInset:)]) {
        [tableView setValue:[NSValue valueWithUIEdgeInsets:UIEdgeInsetsZero] forKey:@"separatorInset"];
    }
}

+ (void)styleGoldButton:(UIButton *)btn
{
    [btn setBackgroundImage:[self goldButtonBackground] forState:UIControlStateNormal];
    [btn setTitleColor:[UIColor colorWithRed:0.08f green:0.07f blue:0.04f alpha:1.0f] forState:UIControlStateNormal];
    [btn setTitleShadowColor:[UIColor colorWithWhite:1.0f alpha:0.28f] forState:UIControlStateNormal];
    btn.titleLabel.shadowOffset = CGSizeMake(0, 1);
    btn.titleLabel.font = [UIFont boldSystemFontOfSize:15.0f];
}

+ (void)styleDarkButton:(UIButton *)btn
{
    [btn setBackgroundImage:[self darkButtonBackground] forState:UIControlStateNormal];
    [btn setTitleColor:[self textPrimary] forState:UIControlStateNormal];
    [btn setTitleShadowColor:[UIColor blackColor] forState:UIControlStateNormal];
    btn.titleLabel.shadowOffset = CGSizeMake(0, -1);
    btn.titleLabel.font = [UIFont boldSystemFontOfSize:14.0f];
}

+ (UIView *)styledSectionHeaderWithTitle:(NSString *)title width:(CGFloat)width
{
    UIView *v = [[UIView alloc] initWithFrame:CGRectMake(0, 0, width, 28)];
    v.backgroundColor = [self obsidianBg];
    UILabel *lbl = [[UILabel alloc] initWithFrame:CGRectMake(14, 4, width - 28, 20)];
    lbl.backgroundColor = [UIColor clearColor];
    lbl.font = [UIFont boldSystemFontOfSize:12.0f];
    lbl.textColor = [self gold];
    lbl.shadowColor = [UIColor blackColor];
    lbl.shadowOffset = CGSizeMake(0, 1);
    lbl.text = [title uppercaseString];
    [v addSubview:lbl];
    return v;
}

+ (NSString *)formatDistance:(double)meters
{
    return [OGGeohash formatDistanceMeters:meters imperial:[TNSettings useImperialUnits]];
}

+ (NSString *)formatRelativeMs:(long long)timestampMs
{
    if (timestampMs <= 0) return @"";
    NSDate *dt = [NSDate dateWithTimeIntervalSince1970:(double)timestampMs / 1000.0];
    return [TNUtils formatRelativeDate:dt];
}

+ (NSString *)formatChatTimeMs:(long long)timestampMs
{
    if (timestampMs <= 0) return @"";
    NSDate *dt = [NSDate dateWithTimeIntervalSince1970:(double)timestampMs / 1000.0];
    static NSDateFormatter *fmt;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        fmt = [[NSDateFormatter alloc] init];
        [fmt setDateFormat:@"HH:mm"];
    });
    return [fmt stringFromDate:dt];
}

+ (void)setAlignment:(UITextAlignment)alignment onLabel:(UILabel *)label
{
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wenum-conversion"
    label.textAlignment = alignment;
#pragma clang diagnostic pop
}

+ (CGSize)measureText:(NSString *)text font:(UIFont *)font width:(CGFloat)width
{
    if (!text.length) return CGSizeZero;
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wenum-conversion"
    return [text sizeWithFont:font constrainedToSize:CGSizeMake(width, 2000.0f) lineBreakMode:UILineBreakModeWordWrap];
#pragma clang diagnostic pop
}

@end
