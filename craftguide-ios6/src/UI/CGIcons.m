#import "CGIcons.h"

@implementation CGIcons

+ (UIImage *)tabCraftingIcon {
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(30, 30), NO, 0.0);
    [[UIColor whiteColor] setStroke];
    [[UIColor whiteColor] setFill];
    
    // Pickaxe vector icon
    UIBezierPath *handle = [UIBezierPath bezierPath];
    [handle moveToPoint:CGPointMake(7, 23)];
    [handle addLineToPoint:CGPointMake(20, 10)];
    handle.lineWidth = 2.8;
    handle.lineCapStyle = kCGLineCapRound;
    [handle stroke];
    
    UIBezierPath *head = [UIBezierPath bezierPath];
    [head moveToPoint:CGPointMake(13, 6)];
    [head addQuadCurveToPoint:CGPointMake(24, 17) controlPoint:CGPointMake(21, 9)];
    head.lineWidth = 3.2;
    head.lineCapStyle = kCGLineCapRound;
    [head stroke];
    
    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

+ (UIImage *)tabMobsIcon {
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(30, 30), NO, 0.0);
    [[UIColor whiteColor] setStroke];
    [[UIColor whiteColor] setFill];
    
    // Crossed swords / creature emblem vector icon
    UIBezierPath *blade = [UIBezierPath bezierPath];
    [blade moveToPoint:CGPointMake(7, 23)];
    [blade addLineToPoint:CGPointMake(23, 7)];
    blade.lineWidth = 2.8;
    blade.lineCapStyle = kCGLineCapRound;
    [blade stroke];
    
    UIBezierPath *guard = [UIBezierPath bezierPath];
    [guard moveToPoint:CGPointMake(8, 14)];
    [guard addLineToPoint:CGPointMake(16, 22)];
    guard.lineWidth = 2.6;
    guard.lineCapStyle = kCGLineCapRound;
    [guard stroke];
    
    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

+ (UIImage *)tabBlocksIcon {
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(30, 30), NO, 0.0);
    [[UIColor whiteColor] setStroke];
    
    // Isometric 3D cube vector icon
    UIBezierPath *cube = [UIBezierPath bezierPath];
    // Top diamond
    [cube moveToPoint:CGPointMake(15, 5)];
    [cube addLineToPoint:CGPointMake(24, 10)];
    [cube addLineToPoint:CGPointMake(15, 15)];
    [cube addLineToPoint:CGPointMake(6, 10)];
    [cube closePath];
    // Outer hexagon bottom
    [cube moveToPoint:CGPointMake(6, 10)];
    [cube addLineToPoint:CGPointMake(6, 20)];
    [cube addLineToPoint:CGPointMake(15, 25)];
    [cube addLineToPoint:CGPointMake(24, 20)];
    [cube addLineToPoint:CGPointMake(24, 10)];
    // Center vertical edge
    [cube moveToPoint:CGPointMake(15, 15)];
    [cube addLineToPoint:CGPointMake(15, 25)];
    cube.lineWidth = 2.0;
    cube.lineJoinStyle = kCGLineJoinRound;
    [cube stroke];
    
    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

+ (UIImage *)tabBrewingIcon {
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(30, 30), NO, 0.0);
    [[UIColor whiteColor] setStroke];
    [[UIColor whiteColor] setFill];
    
    // Potion flask vector icon
    UIBezierPath *flask = [UIBezierPath bezierPath];
    [flask moveToPoint:CGPointMake(12, 6)];
    [flask addLineToPoint:CGPointMake(18, 6)];
    [flask moveToPoint:CGPointMake(13, 6)];
    [flask addLineToPoint:CGPointMake(13, 12)];
    [flask addLineToPoint:CGPointMake(7, 22)];
    [flask addQuadCurveToPoint:CGPointMake(10, 25) controlPoint:CGPointMake(7, 25)];
    [flask addLineToPoint:CGPointMake(20, 25)];
    [flask addQuadCurveToPoint:CGPointMake(23, 22) controlPoint:CGPointMake(23, 25)];
    [flask addLineToPoint:CGPointMake(17, 12)];
    [flask addLineToPoint:CGPointMake(17, 6)];
    flask.lineWidth = 2.0;
    flask.lineJoinStyle = kCGLineJoinRound;
    flask.lineCapStyle = kCGLineCapRound;
    [flask stroke];
    
    // Liquid level line
    UIBezierPath *liquid = [UIBezierPath bezierPath];
    [liquid moveToPoint:CGPointMake(9.5, 19)];
    [liquid addLineToPoint:CGPointMake(20.5, 19)];
    liquid.lineWidth = 1.8;
    [liquid stroke];
    
    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

@end
