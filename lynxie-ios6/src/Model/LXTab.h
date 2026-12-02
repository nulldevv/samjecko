#import <Foundation/Foundation.h>
#import "LXPageDocument.h"

@interface LXTab : NSObject

@property (nonatomic, copy) NSString *tabID;
@property (nonatomic, strong) NSURL *currentURL;
@property (nonatomic, copy) NSString *title;
@property (nonatomic, strong) LXPageDocument *currentDocument;
@property (nonatomic, assign) BOOL isLoading;
@property (nonatomic, assign) CGPoint scrollOffset;

- (BOOL)canGoBack;
- (BOOL)canGoForward;
- (NSURL *)goBack;
- (NSURL *)goForward;
- (void)recordNavigationToURL:(NSURL *)url;

@end
