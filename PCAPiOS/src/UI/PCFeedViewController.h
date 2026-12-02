#import <UIKit/UIKit.h>

@interface PCFeedViewController : UIViewController

@property (nonatomic, copy) NSString *lockedAppBundleId;
@property (nonatomic, copy) NSString *lockedHostFilter;

- (instancetype)initWithAppBundleId:(NSString *)appBundleId hostFilter:(NSString *)hostFilter;

@end
