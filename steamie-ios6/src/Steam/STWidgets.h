#import "ALTheme.h"
#import "STServices.h"

@interface STImageView : UIImageView
@property(nonatomic, strong) STNHTTPTask *loadTask;
@property(nonatomic, copy) NSString *imageURL;
@property(nonatomic) BOOL fullSize;
- (void)loadURL:(NSString *)url;
@end

UITableViewCell *STRow(UITableView *table, NSString *title, NSString *detail, BOOL arrow);
void STChoose(UIViewController *controller, NSString *title, NSArray *choices, void (^selected)(NSInteger));
void STPrompt(UIViewController *controller, NSString *title, NSString *initial, BOOL multiline,
              void (^accepted)(NSString *));
void STInfo(NSString *message);
void STOpenGame(UIViewController *controller, NSDictionary *game);
void STOpenText(UIViewController *controller, NSString *title, NSString *text);
void STRequestNotifications(void);
UIView *STDiagnosticChoice(void);
CGFloat STFeatureFooterHeight(UITableView *table, NSString *text);
UIView *STFeatureFooter(UITableView *table, NSString *text);

@interface STTextController : UIViewController
@property(nonatomic, copy) NSString *text;
@end
@interface STGalleryController : UIViewController
@property(nonatomic, strong) NSArray *images;
@property(nonatomic) NSUInteger index;
@end
@interface STVideoController : UIViewController
@property(nonatomic, copy) NSString *videoURL;
@end
@interface STLinkController : UIViewController
@property(nonatomic, copy) NSString *url;
@end
