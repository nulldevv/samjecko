#import <UIKit/UIKit.h>

@protocol TRAddTorrentDelegate <NSObject>
- (void)didAddTorrentSuccessfully;
@end

@interface TRAddTorrentViewController : UIViewController

@property (nonatomic, weak) id<TRAddTorrentDelegate> delegate;

@end
