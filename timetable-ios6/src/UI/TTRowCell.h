#import <UIKit/UIKit.h>

// A table row with a coloured badge (the line), two text lines and a time with its status on the right.
@interface TTRowCell : UITableViewCell
@property (nonatomic, strong, readonly) UILabel *badgeLabel;
@property (nonatomic, strong, readonly) UILabel *primaryLabel;
@property (nonatomic, strong, readonly) UILabel *secondaryLabel;
@property (nonatomic, strong, readonly) UILabel *timeLabel;
@property (nonatomic, strong, readonly) UILabel *statusLabel;
- (void)setBadge:(NSString *)text color:(UIColor *)color textColor:(UIColor *)textColor;
- (void)setTime:(NSString *)time struck:(BOOL)struck status:(NSString *)status statusColor:(UIColor *)statusColor;
@end

extern const CGFloat TTRowHeight;
