#import <UIKit/UIKit.h>

@interface AUTheme : NSObject

+ (instancetype)sharedTheme;

@property (nonatomic, readonly) BOOL isDark;

// Core Colors
- (UIColor *)navBarTintColor;
- (UIColor *)backgroundColor;
- (UIColor *)tableBackgroundColor;
- (UIColor *)cellBackgroundColor;
- (UIColor *)cellCardTopHighlightColor;
- (UIColor *)cellCardBorderColor;
- (UIColor *)cardBackgroundColor;
- (UIColor *)primaryTextColor;
- (UIColor *)secondaryTextColor;
- (UIColor *)separatorColor;
- (UIColor *)codeTextColor;

// Hardware LCD Readout Container
- (UIColor *)lcdContainerBackgroundColor;
- (UIColor *)lcdContainerBorderColor;
- (UIColor *)lcdContainerInnerShadowColor;
- (UIColor *)lcdDigitColor;
- (UIColor *)lcdDigitShadowColor;
- (CGSize)lcdDigitShadowOffset;

// Typography Shadow Helpers
- (UIColor *)textShadowColor;
- (CGSize)textShadowOffset;

// Ring / Meter Colors
- (UIColor *)ringNormalColor;
- (UIColor *)ringWarningColor;
- (UIColor *)ringUrgentColor;

// Texture Patterns
- (UIImage *)linenPatternImage;

// Dynamic Graphics
- (UIImage *)navigationBarBackgroundImage;
- (UIButton *)glossyButtonWithTitle:(NSString *)title
                              color:(UIColor *)baseColor
                              frame:(CGRect)frame
                             target:(id)target
                             action:(SEL)action;

@end
