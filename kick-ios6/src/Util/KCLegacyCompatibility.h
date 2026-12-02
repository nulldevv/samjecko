#import <UIKit/UIKit.h>
#import "KCFoundationCompatibility.h"
#import <CoreText/CoreText.h>
@interface KCCompatibleParagraphStyle : NSObject <NSCopying>
@property(nonatomic) CGFloat headIndent,firstLineHeadIndent;
@property(nonatomic) NSInteger lineBreakMode,alignment;
@end
NSString *KCFontKey(void);NSString *KCColorKey(void);NSString *KCParagraphKey(void);NSString *KCBackgroundKey(void);NSString *KCUnderlineKey(void);NSString *KCStrikeKey(void);
NSAttributedString *KCCoreTextString(NSAttributedString *text);
UIImage *KCStretchImage(UIImage *image,UIEdgeInsets insets);
CGSize KCMeasureAttributed(NSAttributedString *text,CGFloat width);
@interface KCAttributedLabel : UILabel
@property(nonatomic,copy) NSAttributedString *attributedText;
@end
void KCSetAttributedText(UILabel *label,NSAttributedString *text);
#if __IPHONE_OS_VERSION_MIN_REQUIRED < 60000
#define NSLineBreakMode UILineBreakMode
#define NSMutableParagraphStyle KCCompatibleParagraphStyle
#define NSFontAttributeName KCFontKey()
#define NSForegroundColorAttributeName KCColorKey()
#define NSParagraphStyleAttributeName KCParagraphKey()
#define NSBackgroundColorAttributeName KCBackgroundKey()
#define NSUnderlineStyleAttributeName KCUnderlineKey()
#define NSStrikethroughStyleAttributeName KCStrikeKey()
#define NSUnderlineStyleSingle 1
#define NSTextAlignmentCenter UITextAlignmentCenter
#define NSTextAlignmentLeft UITextAlignmentLeft
#define NSTextAlignmentRight UITextAlignmentRight
#define NSLineBreakByWordWrapping UILineBreakModeWordWrap
#define NSLineBreakByCharWrapping UILineBreakModeCharacterWrap
#define NSLineBreakByTruncatingMiddle UILineBreakModeMiddleTruncation
#define NSLineBreakByTruncatingTail UILineBreakModeTailTruncation
#endif
