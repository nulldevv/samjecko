#import <UIKit/UIKit.h>
#import "TWFoundationCompatibility.h"
#import <CoreText/CoreText.h>
@interface TWCompatibleParagraphStyle : NSObject <NSCopying>
@property(nonatomic) CGFloat headIndent,firstLineHeadIndent;
@property(nonatomic) NSInteger lineBreakMode,alignment;
@end
NSString *TWFontKey(void);NSString *TWColorKey(void);NSString *TWParagraphKey(void);NSString *TWBackgroundKey(void);NSString *TWUnderlineKey(void);NSString *TWStrikeKey(void);
NSAttributedString *TWCoreTextString(NSAttributedString *text);
UIImage *TWStretchImage(UIImage *image,UIEdgeInsets insets);
CGSize TWMeasureAttributed(NSAttributedString *text,CGFloat width);
@interface TWAttributedLabel : UILabel
@property(nonatomic,copy) NSAttributedString *attributedText;
@end
void TWSetAttributedText(UILabel *label,NSAttributedString *text);
#if __IPHONE_OS_VERSION_MIN_REQUIRED < 60000
#define NSMutableParagraphStyle TWCompatibleParagraphStyle
#define NSFontAttributeName TWFontKey()
#define NSForegroundColorAttributeName TWColorKey()
#define NSParagraphStyleAttributeName TWParagraphKey()
#define NSBackgroundColorAttributeName TWBackgroundKey()
#define NSUnderlineStyleAttributeName TWUnderlineKey()
#define NSStrikethroughStyleAttributeName TWStrikeKey()
#define NSUnderlineStyleSingle 1
#define NSTextAlignmentCenter UITextAlignmentCenter
#define NSTextAlignmentLeft UITextAlignmentLeft
#define NSTextAlignmentRight UITextAlignmentRight
#define NSLineBreakByWordWrapping UILineBreakModeWordWrap
#define NSLineBreakByCharWrapping UILineBreakModeCharacterWrap
#define NSLineBreakByTruncatingMiddle UILineBreakModeMiddleTruncation
#define NSLineBreakByTruncatingTail UILineBreakModeTailTruncation
#endif
