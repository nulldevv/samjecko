#import <UIKit/UIKit.h>
#import "TSFoundationCompatibility.h"
#import <CoreText/CoreText.h>

@interface TSCompatibleParagraphStyle : NSObject <NSCopying>
@property(nonatomic) CGFloat headIndent, firstLineHeadIndent;
@property(nonatomic) NSInteger lineBreakMode, alignment;
@end

NSString *TSFontKey(void);
NSString *TSColorKey(void);
NSString *TSParagraphKey(void);
NSString *TSBackgroundKey(void);
NSString *TSUnderlineKey(void);
NSString *TSStrikeKey(void);
NSAttributedString *TSCoreTextString(NSAttributedString *text);
UIImage *TSStretchImage(UIImage *image, UIEdgeInsets insets);
CGSize TSMeasureAttributed(NSAttributedString *text, CGFloat width);

@interface TSAttributedLabel : UILabel
@property(nonatomic, copy) NSAttributedString *attributedText;
@end

void TSSetAttributedText(UILabel *label, NSAttributedString *text);

#if __IPHONE_OS_VERSION_MIN_REQUIRED < 60000
#define NSLineBreakMode UILineBreakMode
#define NSMutableParagraphStyle TSCompatibleParagraphStyle
#define NSFontAttributeName TSFontKey()
#define NSForegroundColorAttributeName TSColorKey()
#define NSParagraphStyleAttributeName TSParagraphKey()
#define NSBackgroundColorAttributeName TSBackgroundKey()
#define NSUnderlineStyleAttributeName TSUnderlineKey()
#define NSStrikethroughStyleAttributeName TSStrikeKey()
#define NSUnderlineStyleSingle 1
#define NSTextAlignmentCenter UITextAlignmentCenter
#define NSTextAlignmentLeft UITextAlignmentLeft
#define NSTextAlignmentRight UITextAlignmentRight
#define NSLineBreakByWordWrapping UILineBreakModeWordWrap
#define NSLineBreakByCharWrapping UILineBreakModeCharacterWrap
#define NSLineBreakByTruncatingMiddle UILineBreakModeMiddleTruncation
#define NSLineBreakByTruncatingTail UILineBreakModeTailTruncation
#endif
