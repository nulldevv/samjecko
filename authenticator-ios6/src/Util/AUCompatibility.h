#import <UIKit/UIKit.h>
#import <Foundation/Foundation.h>

#if __IPHONE_OS_VERSION_MAX_ALLOWED < 60000
#define NSLineBreakMode UILineBreakMode
#define NSLineBreakByWordWrapping UILineBreakModeWordWrap
#define NSLineBreakByCharWrapping UILineBreakModeCharacterWrap
#define NSLineBreakByTruncatingTail UILineBreakModeTailTruncation
#define NSLineBreakByTruncatingMiddle UILineBreakModeMiddleTruncation
#define NSTextAlignment UITextAlignment
#define NSTextAlignmentLeft UITextAlignmentLeft
#define NSTextAlignmentCenter UITextAlignmentCenter
#define NSTextAlignmentRight UITextAlignmentRight
#endif

// iOS 5 Subscripting Support
@interface NSArray (AUEarlierFoundation)
- (id)firstObject;
- (id)objectAtIndexedSubscript:(NSUInteger)index;
@end

@interface NSMutableArray (AUEarlierFoundation)
- (void)setObject:(id)object atIndexedSubscript:(NSUInteger)index;
@end

@interface NSDictionary (AUEarlierFoundation)
- (id)objectForKeyedSubscript:(id)key;
@end

@interface NSMutableDictionary (AUEarlierFoundation)
- (void)setObject:(id)object forKeyedSubscript:(id<NSCopying>)key;
@end

// Helpers for cross-version compatibility
BOOL AUIsIOS7OrLater(void);
BOOL AUIsIOS6OrLater(void);
void AUDisableExtendedLayout(UIViewController *vc);
CGSize AUStringSize(NSString *str, UIFont *font);
CGSize AUStringSizeConstrained(NSString *str, UIFont *font, CGSize maxSize, NSLineBreakMode lineBreakMode);
void AUShowActionSheet(UIActionSheet *sheet, UIView *view, UIBarButtonItem *barButtonItem, CGRect fromRect);
