#import <UIKit/UIKit.h>

@interface OGTheme : NSObject

+ (UIColor *)obsidianBg;
+ (UIColor *)elevatedBg;
+ (UIColor *)cardBg;
+ (UIColor *)hairline;
+ (UIColor *)gold;
+ (UIColor *)goldLight;
+ (UIColor *)goldDark;
+ (UIColor *)textPrimary;
+ (UIColor *)textSecondary;
+ (UIColor *)onlineGreen;
+ (UIColor *)dangerRed;
+ (UIColor *)outgoingBubbleBg;
+ (UIColor *)incomingBubbleBg;

+ (void)applyGlobalAppearance;
+ (void)styleNavigationController:(UINavigationController *)nav;
+ (void)styleTableView:(UITableView *)tableView;

+ (UIImage *)navBarBackgroundForHeight:(CGFloat)height;
+ (UIImage *)tabBarBackground;
+ (UIImage *)goldButtonBackground;
+ (UIImage *)darkButtonBackground;
+ (UIImage *)tilePlaceholderImage;
+ (UIImage *)glossyBadgeImageWithColor:(UIColor *)color;

+ (void)styleGoldButton:(UIButton *)btn;
+ (void)styleDarkButton:(UIButton *)btn;
+ (UIView *)styledSectionHeaderWithTitle:(NSString *)title width:(CGFloat)width;

+ (NSString *)formatDistance:(double)meters;
+ (NSString *)formatRelativeMs:(long long)timestampMs;
+ (NSString *)formatChatTimeMs:(long long)timestampMs;

+ (void)setAlignment:(UITextAlignment)alignment onLabel:(UILabel *)label;
+ (CGSize)measureText:(NSString *)text font:(UIFont *)font width:(CGFloat)width;

@end
