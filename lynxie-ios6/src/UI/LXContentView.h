#import <UIKit/UIKit.h>
#import "LXPageDocument.h"

@class LXContentView;

@protocol LXContentViewDelegate <NSObject>
@optional
- (void)contentView:(LXContentView *)view didSelectLinkURL:(NSURL *)url;
- (void)contentView:(LXContentView *)view didLongPressLinkURL:(NSURL *)url;
- (void)contentView:(LXContentView *)view didSubmitFormAction:(NSString *)action method:(NSString *)method fields:(NSDictionary *)fields;
- (void)contentView:(LXContentView *)view didRequestLoadImageURL:(NSURL *)imageURL;
- (void)contentView:(LXContentView *)view didRequestLoadImageWithID:(NSString *)imageID url:(NSURL *)imageURL;
@end

@interface LXContentView : UIView

@property (nonatomic, weak) id<LXContentViewDelegate> delegate;
@property (nonatomic, strong, readonly) LXPageDocument *document;
@property (nonatomic, strong, readonly) UIWebView *webView;

- (void)displayDocument:(LXPageDocument *)document;
- (void)refreshAppearance;
- (void)replaceImagePlaceholderURL:(NSURL *)url withBase64Data:(NSData *)data mimeType:(NSString *)mimeType;
- (void)replaceImagePlaceholderWithID:(NSString *)imageID url:(NSURL *)url data:(NSData *)data mimeType:(NSString *)mimeType;

@end
