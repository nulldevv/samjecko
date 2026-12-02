#import "LXIcons.h"

static UIImage *LXDrawIcon(CGSize size, void (^draw)(CGContextRef ctx))
{
    UIGraphicsBeginImageContextWithOptions(size, NO, 0);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    [[UIColor whiteColor] setFill];
    [[UIColor whiteColor] setStroke];
    draw(ctx);
    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

@implementation LXIcons

+ (UIImage *)backIcon
{
    return LXDrawIcon(CGSizeMake(24, 24), ^(CGContextRef ctx) {
        UIBezierPath *p = [UIBezierPath bezierPath];
        [p moveToPoint:CGPointMake(15.5, 4.5)];
        [p addLineToPoint:CGPointMake(7.5, 12.0)];
        [p addLineToPoint:CGPointMake(15.5, 19.5)];
        p.lineWidth = 2.8;
        p.lineCapStyle = kCGLineCapRound;
        p.lineJoinStyle = kCGLineJoinRound;
        [p stroke];
    });
}

+ (UIImage *)forwardIcon
{
    return LXDrawIcon(CGSizeMake(24, 24), ^(CGContextRef ctx) {
        UIBezierPath *p = [UIBezierPath bezierPath];
        [p moveToPoint:CGPointMake(8.5, 4.5)];
        [p addLineToPoint:CGPointMake(16.5, 12.0)];
        [p addLineToPoint:CGPointMake(8.5, 19.5)];
        p.lineWidth = 2.8;
        p.lineCapStyle = kCGLineCapRound;
        p.lineJoinStyle = kCGLineJoinRound;
        [p stroke];
    });
}

+ (UIImage *)reloadIcon
{
    return LXDrawIcon(CGSizeMake(20, 20), ^(CGContextRef ctx) {
        CGPoint center = CGPointMake(10.0, 10.0);
        CGFloat r = 6.2;
        CGFloat start = -M_PI_4;
        CGFloat end = 1.25 * M_PI;

        UIBezierPath *arc = [UIBezierPath bezierPathWithArcCenter:center
                                                           radius:r
                                                       startAngle:start
                                                         endAngle:end
                                                        clockwise:YES];
        arc.lineWidth = 2.2;
        arc.lineCapStyle = kCGLineCapRound;
        [arc stroke];

        // Arrow head at arc start
        CGPoint tip = CGPointMake(center.x + r * cos(start), center.y + r * sin(start));
        UIBezierPath *arrow = [UIBezierPath bezierPath];
        [arrow moveToPoint:CGPointMake(tip.x - 1.0, tip.y - 4.5)];
        [arrow addLineToPoint:CGPointMake(tip.x + 3.0, tip.y + 0.5)];
        [arrow addLineToPoint:CGPointMake(tip.x - 3.5, tip.y + 2.5)];
        [arrow closePath];
        [arrow fill];
    });
}

+ (UIImage *)stopIcon
{
    return LXDrawIcon(CGSizeMake(20, 20), ^(CGContextRef ctx) {
        UIBezierPath *p = [UIBezierPath bezierPath];
        [p moveToPoint:CGPointMake(5.5, 5.5)];
        [p addLineToPoint:CGPointMake(14.5, 14.5)];
        [p moveToPoint:CGPointMake(14.5, 5.5)];
        [p addLineToPoint:CGPointMake(5.5, 14.5)];
        p.lineWidth = 2.4;
        p.lineCapStyle = kCGLineCapRound;
        [p stroke];
    });
}

+ (UIImage *)bookmarksIcon
{
    return LXDrawIcon(CGSizeMake(24, 24), ^(CGContextRef ctx) {
        // Classic Ribbon Bookmark with Chevron Notch & Cutout Star
        UIBezierPath *ribbon = [UIBezierPath bezierPath];
        [ribbon moveToPoint:CGPointMake(6.0, 2.5)];
        [ribbon addLineToPoint:CGPointMake(18.0, 2.5)];
        [ribbon addLineToPoint:CGPointMake(18.0, 21.5)];
        [ribbon addLineToPoint:CGPointMake(12.0, 16.5)];
        [ribbon addLineToPoint:CGPointMake(6.0, 21.5)];
        [ribbon closePath];

        // 5-point star cutout at center (12, 9.5)
        CGPoint sc = CGPointMake(12.0, 9.5);
        CGFloat rOut = 3.6;
        CGFloat rIn = 1.6;
        for (int i = 0; i < 5; i++) {
            CGFloat aOut = -M_PI_2 + i * (2.0 * M_PI / 5.0);
            CGFloat aIn = aOut + (M_PI / 5.0);
            CGPoint pOut = CGPointMake(sc.x + rOut * cos(aOut), sc.y + rOut * sin(aOut));
            CGPoint pIn = CGPointMake(sc.x + rIn * cos(aIn), sc.y + rIn * sin(aIn));
            if (i == 0) {
                [ribbon moveToPoint:pOut];
            } else {
                [ribbon addLineToPoint:pOut];
            }
            [ribbon addLineToPoint:pIn];
        }
        [ribbon closePath];

        ribbon.usesEvenOddFillRule = YES;
        [ribbon fill];
    });
}

+ (UIImage *)tabsIconWithCount:(NSUInteger)count
{
    return LXDrawIcon(CGSizeMake(24, 24), ^(CGContextRef ctx) {
        // Back square card
        UIBezierPath *back = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(8.0, 3.5, 12.5, 12.5) cornerRadius:2.5];
        back.lineWidth = 1.6;
        [back stroke];

        // Front square card
        CGRect frontRect = CGRectMake(3.5, 8.0, 12.5, 12.5);
        UIBezierPath *front = [UIBezierPath bezierPathWithRoundedRect:frontRect cornerRadius:2.5];
        [[UIColor colorWithWhite:0.15 alpha:1.0] setFill];
        [front fill];
        [[UIColor whiteColor] setStroke];
        front.lineWidth = 1.6;
        [front stroke];

        // Count digit
        NSString *str = [NSString stringWithFormat:@"%lu", (unsigned long)count];
        UIFont *font = [UIFont boldSystemFontOfSize:10];
        CGSize s = [str sizeWithFont:font];
        CGRect r = CGRectMake(frontRect.origin.x + (frontRect.size.width - s.width) / 2.0,
                              frontRect.origin.y + (frontRect.size.height - s.height) / 2.0,
                              s.width, s.height);
        [[UIColor whiteColor] setFill];
        [str drawInRect:r withFont:font];
    });
}

+ (UIImage *)linksListIcon
{
    return LXDrawIcon(CGSizeMake(24, 24), ^(CGContextRef ctx) {
        // Lynx links symbol: crisp vector brackets [#]
        // Left bracket
        UIBezierPath *lb = [UIBezierPath bezierPath];
        [lb moveToPoint:CGPointMake(5.5, 4.0)];
        [lb addLineToPoint:CGPointMake(2.5, 4.0)];
        [lb addLineToPoint:CGPointMake(2.5, 20.0)];
        [lb addLineToPoint:CGPointMake(5.5, 20.0)];
        lb.lineWidth = 2.2;
        lb.lineCapStyle = kCGLineCapRound;
        lb.lineJoinStyle = kCGLineJoinRound;
        [lb stroke];

        // Right bracket
        UIBezierPath *rb = [UIBezierPath bezierPath];
        [rb moveToPoint:CGPointMake(18.5, 4.0)];
        [rb addLineToPoint:CGPointMake(21.5, 4.0)];
        [rb addLineToPoint:CGPointMake(21.5, 20.0)];
        [rb addLineToPoint:CGPointMake(18.5, 20.0)];
        rb.lineWidth = 2.2;
        rb.lineCapStyle = kCGLineCapRound;
        rb.lineJoinStyle = kCGLineJoinRound;
        [rb stroke];

        // Vector # hash symbol
        UIBezierPath *hash = [UIBezierPath bezierPath];
        // Vertical slanted bars
        [hash moveToPoint:CGPointMake(10.0, 6.5)];
        [hash addLineToPoint:CGPointMake(8.5, 17.5)];
        [hash moveToPoint:CGPointMake(15.5, 6.5)];
        [hash addLineToPoint:CGPointMake(14.0, 17.5)];
        // Horizontal crossbars
        [hash moveToPoint:CGPointMake(6.5, 9.8)];
        [hash addLineToPoint:CGPointMake(17.5, 9.8)];
        [hash moveToPoint:CGPointMake(6.0, 14.2)];
        [hash addLineToPoint:CGPointMake(17.0, 14.2)];
        hash.lineWidth = 2.0;
        hash.lineCapStyle = kCGLineCapRound;
        [hash stroke];
    });
}

+ (UIImage *)actionIcon
{
    return LXDrawIcon(CGSizeMake(24, 24), ^(CGContextRef ctx) {
        // iOS Action / Share tray
        UIBezierPath *box = [UIBezierPath bezierPath];
        [box moveToPoint:CGPointMake(6.5, 10.0)];
        [box addLineToPoint:CGPointMake(4.0, 10.0)];
        [box addLineToPoint:CGPointMake(4.0, 20.5)];
        [box addLineToPoint:CGPointMake(20.0, 20.5)];
        [box addLineToPoint:CGPointMake(20.0, 10.0)];
        [box addLineToPoint:CGPointMake(17.5, 10.0)];
        box.lineWidth = 2.0;
        box.lineCapStyle = kCGLineCapRound;
        box.lineJoinStyle = kCGLineJoinRound;
        [box stroke];

        // Arrow shaft
        UIBezierPath *arrow = [UIBezierPath bezierPath];
        [arrow moveToPoint:CGPointMake(12.0, 15.0)];
        [arrow addLineToPoint:CGPointMake(12.0, 3.5)];
        arrow.lineWidth = 2.2;
        arrow.lineCapStyle = kCGLineCapRound;
        [arrow stroke];

        // Arrow head
        UIBezierPath *head = [UIBezierPath bezierPath];
        [head moveToPoint:CGPointMake(7.5, 8.0)];
        [head addLineToPoint:CGPointMake(12.0, 3.5)];
        [head addLineToPoint:CGPointMake(16.5, 8.0)];
        head.lineWidth = 2.2;
        head.lineCapStyle = kCGLineCapRound;
        head.lineJoinStyle = kCGLineJoinRound;
        [head stroke];
    });
}

+ (UIImage *)settingsIcon
{
    return LXDrawIcon(CGSizeMake(24, 24), ^(CGContextRef ctx) {
        // Detailed 6-tooth mechanical gear with center circular cutout
        CGPoint center = CGPointMake(12.0, 12.0);
        CGFloat rOut = 10.5;   // Tooth tip
        CGFloat rIn = 7.6;     // Tooth root
        CGFloat rHole = 3.4;   // Center hole
        int numTeeth = 6;
        CGFloat delta = (2.0 * M_PI) / (CGFloat)numTeeth;

        UIBezierPath *gear = [UIBezierPath bezierPath];

        for (int i = 0; i < numTeeth; i++) {
            CGFloat theta = i * delta;
            CGFloat a1 = theta - 0.28; // Root start before tooth
            CGFloat a2 = theta - 0.16; // Tooth tip start
            CGFloat a3 = theta + 0.16; // Tooth tip end
            CGFloat a4 = theta + 0.28; // Root end after tooth
            CGFloat aNext = (i + 1) * delta - 0.28;

            CGPoint p1 = CGPointMake(center.x + rIn * cos(a1), center.y + rIn * sin(a1));
            CGPoint p2 = CGPointMake(center.x + rOut * cos(a2), center.y + rOut * sin(a2));
            CGPoint p4 = CGPointMake(center.x + rIn * cos(a4), center.y + rIn * sin(a4));

            if (i == 0) {
                [gear moveToPoint:p1];
            } else {
                [gear addLineToPoint:p1];
            }

            // Tooth flank left
            [gear addLineToPoint:p2];

            // Tooth tip arc
            [gear addArcWithCenter:center radius:rOut startAngle:a2 endAngle:a3 clockwise:YES];

            // Tooth flank right
            [gear addLineToPoint:p4];

            // Root valley arc to next tooth
            [gear addArcWithCenter:center radius:rIn startAngle:a4 endAngle:aNext clockwise:YES];
        }
        [gear closePath];

        // Central circular hole cutout
        [gear moveToPoint:CGPointMake(center.x + rHole, center.y)];
        [gear addArcWithCenter:center radius:rHole startAngle:0 endAngle:2.0 * M_PI clockwise:YES];

        gear.usesEvenOddFillRule = YES;
        [gear fill];
    });
}

+ (UIImage *)readerIconActive:(BOOL)active
{
    return LXDrawIcon(CGSizeMake(24, 24), ^(CGContextRef ctx) {
        if (active) {
            [[UIColor colorWithRed:0.2 green:0.6 blue:1.0 alpha:1.0] setFill];
            [[UIColor colorWithRed:0.2 green:0.6 blue:1.0 alpha:1.0] setStroke];
        } else {
            [[UIColor whiteColor] setFill];
            [[UIColor whiteColor] setStroke];
        }

        // Document sheet with dog-ear corner
        UIBezierPath *sheet = [UIBezierPath bezierPath];
        [sheet moveToPoint:CGPointMake(4.5, 2.5)];
        [sheet addLineToPoint:CGPointMake(15.0, 2.5)];
        [sheet addLineToPoint:CGPointMake(19.5, 7.0)];
        [sheet addLineToPoint:CGPointMake(19.5, 21.5)];
        [sheet addLineToPoint:CGPointMake(4.5, 21.5)];
        [sheet closePath];

        if (active) {
            [sheet fill];
            [[UIColor whiteColor] setFill];
            [[UIColor whiteColor] setStroke];
        } else {
            sheet.lineWidth = 1.8;
            sheet.lineJoinStyle = kCGLineJoinRound;
            [sheet stroke];
        }

        // Dog-ear fold
        UIBezierPath *fold = [UIBezierPath bezierPath];
        [fold moveToPoint:CGPointMake(15.0, 2.5)];
        [fold addLineToPoint:CGPointMake(15.0, 7.0)];
        [fold addLineToPoint:CGPointMake(19.5, 7.0)];
        fold.lineWidth = 1.5;
        fold.lineJoinStyle = kCGLineJoinRound;
        [fold stroke];

        // Headline bar
        UIBezierPath *h = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(7.0, 6.5, 6.0, 2.2) cornerRadius:1.0];
        [h fill];

        // Article body lines
        UIBezierPath *l1 = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(7.0, 11.0, 10.0, 1.8) cornerRadius:0.9];
        [l1 fill];
        UIBezierPath *l2 = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(7.0, 14.5, 10.0, 1.8) cornerRadius:0.9];
        [l2 fill];
        UIBezierPath *l3 = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(7.0, 18.0, 6.5, 1.8) cornerRadius:0.9];
        [l3 fill];
    });
}

@end
