#import <UIKit/UIKit.h>
#import "ALFoundationCompatibility.h"
#import <CoreText/CoreText.h>
@interface ALCompatibleParagraphStyle : NSObject <NSCopying>
@property(nonatomic) CGFloat headIndent,firstLineHeadIndent;
@property(nonatomic) NSInteger lineBreakMode,alignment;
@end
NSString *ALFontKey(void);NSString *ALColorKey(void);NSString *ALParagraphKey(void);NSString *ALBackgroundKey(void);NSString *ALUnderlineKey(void);NSString *ALStrikeKey(void);
NSAttributedString *ALCoreTextString(NSAttributedString *text);
UIImage *ALStretchImage(UIImage *image,UIEdgeInsets insets);
CGSize ALMeasureAttributed(NSAttributedString *text,CGFloat width);
@interface ALAttributedLabel : UILabel
@property(nonatomic,copy) NSAttributedString *attributedText;
@end
void ALSetAttributedText(UILabel *label,NSAttributedString *text);
#if __IPHONE_OS_VERSION_MIN_REQUIRED < 60000
#define NSLineBreakMode UILineBreakMode
#define NSMutableParagraphStyle ALCompatibleParagraphStyle
#define NSFontAttributeName ALFontKey()
#define NSForegroundColorAttributeName ALColorKey()
#define NSParagraphStyleAttributeName ALParagraphKey()
#define NSBackgroundColorAttributeName ALBackgroundKey()
#define NSUnderlineStyleAttributeName ALUnderlineKey()
#define NSStrikethroughStyleAttributeName ALStrikeKey()
#define NSUnderlineStyleSingle 1
#define NSTextAlignmentCenter UITextAlignmentCenter
#define NSTextAlignmentLeft UITextAlignmentLeft
#define NSTextAlignmentRight UITextAlignmentRight
#define NSLineBreakByWordWrapping UILineBreakModeWordWrap
#define NSLineBreakByCharWrapping UILineBreakModeCharacterWrap
#define NSLineBreakByTruncatingMiddle UILineBreakModeMiddleTruncation
#define NSLineBreakByTruncatingTail UILineBreakModeTailTruncation
#endif
