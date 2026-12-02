#import <UIKit/UIKit.h>
#import "AUAccount.h"
#import "AUProgressRingView.h"

@class AUAccountCell;

@protocol AUAccountCellDelegate <NSObject>
@optional
- (void)accountCellDidTapRefreshHOTP:(AUAccountCell *)cell;
@end

@interface AUAccountCell : UITableViewCell

@property (nonatomic, weak) id<AUAccountCellDelegate> delegate;
@property (nonatomic, strong, readonly) AUAccount *account;
@property (nonatomic, assign) BOOL isCodeHidden;

+ (CGFloat)rowHeight;

- (void)configureWithAccount:(AUAccount *)account
                  timeOffset:(NSInteger)timeOffset
                   hideCodes:(BOOL)hideCodes;

- (void)updateTimerWithTimeOffset:(NSInteger)timeOffset;
- (void)applyTheme;

@end
