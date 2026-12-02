#import "TRLegacyCompatibility.h"
#pragma clang diagnostic ignored "-Wunguarded-availability"
#import <objc/runtime.h>

@implementation TRCompatibleParagraphStyle
+ (id)allocWithZone:(NSZone *)zone {
    Class native = NSClassFromString(@"NSMutableParagraphStyle");
    return native ? [native allocWithZone:zone] : [super allocWithZone:zone];
}
- (id)copyWithZone:(NSZone *)zone {
    TRCompatibleParagraphStyle *p = [TRCompatibleParagraphStyle new];
    p.headIndent = self.headIndent;
    p.firstLineHeadIndent = self.firstLineHeadIndent;
    p.lineBreakMode = self.lineBreakMode;
    p.alignment = self.alignment;
    return p;
}
@end

NSString *TRFontKey(void) { return @"NSFont"; }
NSString *TRColorKey(void) { return @"NSColor"; }
NSString *TRParagraphKey(void) { return @"NSParagraphStyle"; }
NSString *TRBackgroundKey(void) { return @"NSBackgroundColor"; }
NSString *TRUnderlineKey(void) { return @"NSUnderline"; }
NSString *TRStrikeKey(void) { return @"NSStrikethrough"; }

NSAttributedString *TRCoreTextString(NSAttributedString *text) {
    NSMutableAttributedString *result = [[NSMutableAttributedString alloc] initWithString:text.string ?: @""];
    [text enumerateAttributesInRange:NSMakeRange(0, text.length) options:0 usingBlock:^(NSDictionary *attrs, NSRange range, BOOL *stop) {
        NSMutableDictionary *out = [NSMutableDictionary dictionary];
        UIFont *font = [attrs objectForKey:TRFontKey()] ?: [UIFont systemFontOfSize:17];
        CTFontRef f = CTFontCreateWithName((__bridge CFStringRef)font.fontName, font.pointSize, NULL);
        out[(__bridge id)kCTFontAttributeName] = (__bridge id)f;
        CFRelease(f);
        UIColor *color = [attrs objectForKey:TRColorKey()] ?: [UIColor blackColor];
        out[(__bridge id)kCTForegroundColorAttributeName] = (__bridge id)color.CGColor;
        id paragraph = [attrs objectForKey:TRParagraphKey()];
        if (paragraph) {
            CGFloat head = [paragraph headIndent], first = [paragraph firstLineHeadIndent];
            CTLineBreakMode mode = (CTLineBreakMode)[paragraph lineBreakMode];
            CTTextAlignment align = [paragraph alignment] == UITextAlignmentCenter ? kCTCenterTextAlignment : [paragraph alignment] == UITextAlignmentRight ? kCTRightTextAlignment : kCTLeftTextAlignment;
            CTParagraphStyleSetting settings[] = {
                {kCTParagraphStyleSpecifierAlignment, sizeof(align), &align},
                {kCTParagraphStyleSpecifierHeadIndent, sizeof(head), &head},
                {kCTParagraphStyleSpecifierFirstLineHeadIndent, sizeof(first), &first},
                {kCTParagraphStyleSpecifierLineBreakMode, sizeof(mode), &mode}
            };
            CTParagraphStyleRef p = CTParagraphStyleCreate(settings, 4);
            out[(__bridge id)kCTParagraphStyleAttributeName] = (__bridge id)p;
            CFRelease(p);
        }
        NSNumber *underline = [attrs objectForKey:TRUnderlineKey()];
        if (underline) out[(__bridge id)kCTUnderlineStyleAttributeName] = underline;
        [result setAttributes:out range:range];
    }];
    return result;
}

CGSize TRMeasureAttributed(NSAttributedString *text, CGFloat width) {
    if (!text.length) return CGSizeZero;
    NSAttributedString *ct = TRCoreTextString(text);
    CTFramesetterRef frames = CTFramesetterCreateWithAttributedString((__bridge CFAttributedStringRef)ct);
    CGSize size = CTFramesetterSuggestFrameSizeWithConstraints(frames, CFRangeMake(0, 0), NULL, CGSizeMake(width, CGFLOAT_MAX), NULL);
    CFRelease(frames);
    return CGSizeMake(ceil(size.width), ceil(size.height) + 2);
}

@implementation TRAttributedLabel {
    NSAttributedString *_earlierAttributedText;
}
- (void)setAttributedText:(NSAttributedString *)text {
    if ([UILabel instancesRespondToSelector:@selector(setAttributedText:)]) {
        [super setAttributedText:text];
        return;
    }
    _earlierAttributedText = [text copy];
    [super setText:text.string];
    [self setNeedsDisplay];
}
- (NSAttributedString *)attributedText {
    return [UILabel instancesRespondToSelector:@selector(attributedText)] ? [super attributedText] : _earlierAttributedText;
}
- (void)setText:(NSString *)text {
    _earlierAttributedText = nil;
    [super setText:text];
}
- (void)drawTextInRect:(CGRect)rect {
    if (!_earlierAttributedText) {
        [super drawTextInRect:rect];
        return;
    }
    NSAttributedString *ct = TRCoreTextString(_earlierAttributedText);
    CTFramesetterRef frames = CTFramesetterCreateWithAttributedString((__bridge CFAttributedStringRef)ct);
    CGContextRef context = UIGraphicsGetCurrentContext();
    CGContextSaveGState(context);
    CGContextSetTextMatrix(context, CGAffineTransformIdentity);
    CGContextTranslateCTM(context, 0, self.bounds.size.height);
    CGContextScaleCTM(context, 1, -1);
    CGMutablePathRef path = CGPathCreateMutable();
    CGPathAddRect(path, NULL, self.bounds);
    CTFrameRef frame = CTFramesetterCreateFrame(frames, CFRangeMake(0, 0), path, NULL);
    CTFrameDraw(frame, context);
    CFRelease(frame);
    CGPathRelease(path);
    CFRelease(frames);
    CGContextRestoreGState(context);
}
@end

UIImage *TRStretchImage(UIImage *image, UIEdgeInsets insets) {
    if ([image respondsToSelector:@selector(resizableImageWithCapInsets:resizingMode:)])
        return [image resizableImageWithCapInsets:insets resizingMode:UIImageResizingModeStretch];
    return [image resizableImageWithCapInsets:insets];
}

void TRSetAttributedText(UILabel *label, NSAttributedString *text) {
    if ([label respondsToSelector:@selector(setAttributedText:)])
        [label setAttributedText:text];
    else
        label.text = text.string;
}
