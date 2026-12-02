#import <UIKit/UIKit.h>
#import "TRFoundationCompatibility.h"
#import <CoreText/CoreText.h>

@interface TRCompatibleParagraphStyle : NSObject <NSCopying>
@property(nonatomic) CGFloat headIndent, firstLineHeadIndent;
@property(nonatomic) NSInteger lineBreakMode, alignment;
@end

NSString *TRFontKey(void);
NSString *TRColorKey(void);
NSString *TRParagraphKey(void);
NSString *TRBackgroundKey(void);
NSString *TRUnderlineKey(void);
NSString *TRStrikeKey(void);
NSAttributedString *TRCoreTextString(NSAttributedString *text);
UIImage *TRStretchImage(UIImage *image, UIEdgeInsets insets);
CGSize TRMeasureAttributed(NSAttributedString *text, CGFloat width);

@interface TRAttributedLabel : UILabel
@property(nonatomic, copy) NSAttributedString *attributedText;
@end

void TRSetAttributedText(UILabel *label, NSAttributedString *text);

#if __IPHONE_OS_VERSION_MIN_REQUIRED < 60000
#define NSLineBreakMode UILineBreakMode
#define NSMutableParagraphStyle TRCompatibleParagraphStyle
#define NSFontAttributeName TRFontKey()
#define NSForegroundColorAttributeName TRColorKey()
#define NSParagraphStyleAttributeName TRParagraphKey()
#define NSBackgroundColorAttributeName TRBackgroundKey()
#define NSUnderlineStyleAttributeName TRUnderlineKey()
#define NSStrikethroughStyleAttributeName TRStrikeKey()
#define NSUnderlineStyleSingle 1
#define NSTextAlignmentCenter UITextAlignmentCenter
#define NSTextAlignmentLeft UITextAlignmentLeft
#define NSTextAlignmentRight UITextAlignmentRight
#define NSLineBreakByWordWrapping UILineBreakModeWordWrap
#define NSLineBreakByCharWrapping UILineBreakModeCharacterWrap
#define NSLineBreakByTruncatingMiddle UILineBreakModeMiddleTruncation
#define NSLineBreakByTruncatingTail UILineBreakModeTailTruncation
#endif
