#import <UIKit/UIKit.h>

@interface TSDiagnosticsViewController : UIViewController <UITableViewDataSource, UITableViewDelegate, UITextFieldDelegate>

- (instancetype)initWithInitialHost:(NSString *)host mode:(NSInteger)mode;
- (void)selectMode:(NSInteger)mode andStart:(BOOL)start;

@end
