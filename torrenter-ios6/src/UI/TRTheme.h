#import <UIKit/UIKit.h>

@interface TRTheme : NSObject

+ (instancetype)shared;

@property (nonatomic, readonly) BOOL isDark;
- (void)setDark:(BOOL)dark;

// Colors
- (UIColor *)backgroundColor;
- (UIColor *)tableBackgroundColor;
- (UIColor *)cellBackgroundColor;
- (UIColor *)primaryTextColor;
- (UIColor *)secondaryTextColor;
- (UIColor *)separatorColor;
- (UIColor *)accentColor;
- (UIColor *)bratGreenColor;
- (UIColor *)emeraldColor;
- (UIColor *)downloadingBlueColor;
- (UIColor *)seedingGreenColor;
- (UIColor *)pausedGreyColor;
- (UIColor *)checkingOrangeColor;
- (UIColor *)errorRedColor;

// Dynamic Graphics
- (UIImage *)pillImageWithColor:(UIColor *)color text:(NSString *)text font:(UIFont *)font;
- (UIImage *)glossyButtonImageWithColor:(UIColor *)color highlighted:(BOOL)highlighted;
- (UIImage *)navigationBarBackgroundImage;
- (void)drawGlossyProgressBarInRect:(CGRect)rect progress:(double)progress animatedStripes:(BOOL)animated;

@end
