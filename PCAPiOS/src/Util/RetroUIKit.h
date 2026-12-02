#import <UIKit/UIKit.h>

// Shared, code-drawn iOS 6 controls. Native UIKit is retained on iOS 5/6.
UISwitch *RetroMakeSwitch(void);
void RetroStyleButton(UIButton *button);
UIColor *RetroGroupedBackground(void);
UIView *RetroSectionHeader(NSString *title, CGFloat width);

@interface RetroAlertView : UIAlertView
@end

@interface RetroActionSheet : UIActionSheet
@end

typedef void (^RetroActionSheetHandler)(NSInteger selectedOptionIndex);

@interface RetroUIKit : NSObject

+ (UIColor *)groupedTableBackgroundColor;
+ (UIButton *)glossyButtonWithTitle:(NSString *)title tint:(UIColor *)tint height:(CGFloat)height;
+ (UIControl *)createSwitch;
+ (void)setSwitch:(UIControl *)sw on:(BOOL)on animated:(BOOL)animated;
+ (BOOL)isSwitchOn:(UIControl *)sw;
+ (void)showAlertWithTitle:(NSString *)title message:(NSString *)message;
+ (void)showActionSheetWithTitle:(NSString *)title
                          inView:(UIView *)view
               cancelButtonTitle:(NSString *)cancelTitle
          destructiveButtonTitle:(NSString *)destructiveTitle
               otherButtonTitles:(NSArray *)otherTitles
                         handler:(RetroActionSheetHandler)handler;

@end
