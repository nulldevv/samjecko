#import "LXHTMLParser.h"
#import "LXLink.h"

@implementation LXHTMLParser

+ (NSString *)decodeHTMLEntities:(NSString *)text
{
    if (!text || text.length == 0) return @"";
    if ([text rangeOfString:@"&"].location == NSNotFound) return text;

    NSMutableString *s = [text mutableCopy];
    [s replaceOccurrencesOfString:@"&nbsp;" withString:@" " options:0 range:NSMakeRange(0, s.length)];
    [s replaceOccurrencesOfString:@"&amp;" withString:@"&" options:0 range:NSMakeRange(0, s.length)];
    [s replaceOccurrencesOfString:@"&lt;" withString:@"<" options:0 range:NSMakeRange(0, s.length)];
    [s replaceOccurrencesOfString:@"&gt;" withString:@">" options:0 range:NSMakeRange(0, s.length)];
    [s replaceOccurrencesOfString:@"&quot;" withString:@"\"" options:0 range:NSMakeRange(0, s.length)];
    [s replaceOccurrencesOfString:@"&#39;" withString:@"'" options:0 range:NSMakeRange(0, s.length)];
    [s replaceOccurrencesOfString:@"&apos;" withString:@"'" options:0 range:NSMakeRange(0, s.length)];
    [s replaceOccurrencesOfString:@"&mdash;" withString:@"—" options:0 range:NSMakeRange(0, s.length)];
    [s replaceOccurrencesOfString:@"&ndash;" withString:@"–" options:0 range:NSMakeRange(0, s.length)];
    [s replaceOccurrencesOfString:@"&copy;" withString:@"©" options:0 range:NSMakeRange(0, s.length)];
    [s replaceOccurrencesOfString:@"&reg;" withString:@"®" options:0 range:NSMakeRange(0, s.length)];
    [s replaceOccurrencesOfString:@"&euro;" withString:@"€" options:0 range:NSMakeRange(0, s.length)];
    [s replaceOccurrencesOfString:@"&pound;" withString:@"£" options:0 range:NSMakeRange(0, s.length)];
    [s replaceOccurrencesOfString:@"&bull;" withString:@"•" options:0 range:NSMakeRange(0, s.length)];

    // Numeric entity decoding &#...; or &#x...;
    NSRegularExpression *regex = [NSRegularExpression regularExpressionWithPattern:@"&#([0-9]{1,7}|x[0-9a-fA-F]{1,6});"
                                                                           options:0
                                                                             error:NULL];
    if (regex) {
        NSArray *matches = [regex matchesInString:s options:0 range:NSMakeRange(0, s.length)];
        for (NSTextCheckingResult *match in [matches reverseObjectEnumerator]) {
            NSString *raw = [s substringWithRange:[match rangeAtIndex:1]];
            uint32_t code = 0;
            if ([raw hasPrefix:@"x"] || [raw hasPrefix:@"X"]) {
                NSScanner *sc = [NSScanner scannerWithString:[raw substringFromIndex:1]];
                unsigned int hexVal = 0;
                if ([sc scanHexInt:&hexVal]) code = hexVal;
            } else {
                code = (uint32_t)[raw integerValue];
            }
            if (code > 0 && code <= 0x10FFFF) {
                // UTF-16 surrogate conversion if necessary
                NSString *rep = nil;
                if (code <= 0xFFFF) {
                    unichar c = (unichar)code;
                    rep = [NSString stringWithCharacters:&c length:1];
                } else {
                    code -= 0x10000;
                    unichar high = (unichar)((code >> 10) + 0xD800);
                    unichar low = (unichar)((code & 0x3FF) + 0xDC00);
                    unichar chars[2] = { high, low };
                    rep = [NSString stringWithCharacters:chars length:2];
                }
                if (rep) {
                    [s replaceCharactersInRange:match.range withString:rep];
                }
            }
        }
    }
    return s;
}

+ (NSString *)stripHTMLTags:(NSString *)html
{
    if (!html || html.length == 0) return @"";
    NSRegularExpression *regex = [NSRegularExpression regularExpressionWithPattern:@"<[^>]+>"
                                                                           options:0
                                                                             error:NULL];
    NSString *clean = [regex stringByReplacingMatchesInString:html
                                                      options:0
                                                        range:NSMakeRange(0, html.length)
                                                 withTemplate:@" "];
    return [self decodeHTMLEntities:clean];
}

+ (NSString *)sanitizeCSS:(NSString *)css
{
    if (!css || css.length == 0) return @"";
    NSMutableString *s = [css mutableCopy];

    // Strip @import to prevent fetching external CSS
    NSRegularExpression *importRegex = [NSRegularExpression regularExpressionWithPattern:@"@import[^;]+;"
                                                                                 options:NSRegularExpressionCaseInsensitive
                                                                                   error:NULL];
    [importRegex replaceMatchesInString:s options:0 range:NSMakeRange(0, s.length) withTemplate:@""];

    // Strip url(...) to avoid downloading fonts/images over GSM
    NSRegularExpression *urlRegex = [NSRegularExpression regularExpressionWithPattern:@"url\\([^)]*\\)"
                                                                              options:NSRegularExpressionCaseInsensitive
                                                                                error:NULL];
    [urlRegex replaceMatchesInString:s options:0 range:NSMakeRange(0, s.length) withTemplate:@"none"];

    // Replace position: fixed with position: static (prevents sticky overlays from blocking screen on iOS 6)
    NSRegularExpression *fixedRegex = [NSRegularExpression regularExpressionWithPattern:@"position\\s*:\\s*fixed"
                                                                                options:NSRegularExpressionCaseInsensitive
                                                                                  error:NULL];
    [fixedRegex replaceMatchesInString:s options:0 range:NSMakeRange(0, s.length) withTemplate:@"position: static"];

    return s;
}

+ (NSString *)sanitizeInlineStyle:(NSString *)style
{
    if (!style || style.length == 0) return @"";

    // Disallow javascript / expressions / behavior
    if ([style rangeOfString:@"javascript:" options:NSCaseInsensitiveSearch].location != NSNotFound ||
        [style rangeOfString:@"expression(" options:NSCaseInsensitiveSearch].location != NSNotFound ||
        [style rangeOfString:@"behavior" options:NSCaseInsensitiveSearch].location != NSNotFound) {
        return @"";
    }

    NSArray *properties = [style componentsSeparatedByString:@";"];
    NSMutableString *outStyle = [NSMutableString string];

    static NSSet *safeProps = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        safeProps = [NSSet setWithObjects:
            @"color", @"background-color", @"background",
            @"font-size", @"font-weight", @"font-style", @"font-family",
            @"text-align", @"text-decoration", @"text-transform", @"line-height", @"letter-spacing",
            @"margin", @"margin-top", @"margin-bottom", @"margin-left", @"margin-right",
            @"padding", @"padding-top", @"padding-bottom", @"padding-left", @"padding-right",
            @"border", @"border-top", @"border-bottom", @"border-left", @"border-right",
            @"border-color", @"border-width", @"border-style", @"border-radius",
            @"display", @"float", @"clear", @"vertical-align",
            @"width", @"max-width", @"min-width", @"height", @"max-height", @"min-height",
            @"list-style", @"list-style-type", @"white-space",
            nil];
    });

    NSCharacterSet *ws = [NSCharacterSet whitespaceAndNewlineCharacterSet];

    for (NSString *prop in properties) {
        NSArray *kv = [prop componentsSeparatedByString:@":"];
        if (kv.count < 2) continue;
        NSString *k = [[kv[0] stringByTrimmingCharactersInSet:ws] lowercaseString];
        NSString *v = [[prop substringFromIndex:[kv[0] length] + 1] stringByTrimmingCharactersInSet:ws];

        // Disallow url() inside values
        if ([v rangeOfString:@"url(" options:NSCaseInsensitiveSearch].location != NSNotFound) {
            continue;
        }

        // Neutralize fixed positioning
        if ([k isEqualToString:@"position"] && [v rangeOfString:@"fixed" options:NSCaseInsensitiveSearch].location != NSNotFound) {
            continue;
        }

        if ([safeProps containsObject:k]) {
            NSString *cleanV = [v stringByReplacingOccurrencesOfString:@"\"" withString:@"'"];
            [outStyle appendFormat:@"%@: %@; ", k, cleanV];
        }
    }

    return [outStyle stringByTrimmingCharactersInSet:ws];
}

static NSDictionary *parseTagAttributes(NSString *attrString)
{
    NSMutableDictionary *dict = [NSMutableDictionary dictionary];
    if (attrString.length == 0) return dict;

    NSScanner *scanner = [NSScanner scannerWithString:attrString];
    [scanner setCharactersToBeSkipped:nil];

    NSMutableCharacterSet *nameChars = [[NSCharacterSet alphanumericCharacterSet] mutableCopy];
    [nameChars addCharactersInString:@"-_:"];

    while (![scanner isAtEnd]) {
        // Skip whitespace
        [scanner scanCharactersFromSet:[NSCharacterSet whitespaceAndNewlineCharacterSet] intoString:NULL];
        if ([scanner isAtEnd]) break;

        // Scan attribute name
        NSString *name = nil;
        [scanner scanCharactersFromSet:nameChars intoString:&name];
        if (name.length == 0) {
            if (![scanner isAtEnd]) {
                [scanner setScanLocation:scanner.scanLocation + 1];
            }
            continue;
        }

        [scanner scanCharactersFromSet:[NSCharacterSet whitespaceAndNewlineCharacterSet] intoString:NULL];
        if (![scanner isAtEnd] && [[attrString substringWithRange:NSMakeRange(scanner.scanLocation, 1)] isEqualToString:@"="]) {
            // skip '='
            [scanner setScanLocation:scanner.scanLocation + 1];
            [scanner scanCharactersFromSet:[NSCharacterSet whitespaceAndNewlineCharacterSet] intoString:NULL];
            if ([scanner isAtEnd]) break;

            NSString *quote = [attrString substringWithRange:NSMakeRange(scanner.scanLocation, 1)];
            if ([quote isEqualToString:@"\""] || [quote isEqualToString:@"'"]) {
                [scanner setScanLocation:scanner.scanLocation + 1];
                NSString *val = nil;
                [scanner scanUpToString:quote intoString:&val];
                dict[[name lowercaseString]] = val ?: @"";
                if (![scanner isAtEnd]) [scanner setScanLocation:scanner.scanLocation + 1]; // skip closing quote
            } else {
                NSString *val = nil;
                [scanner scanUpToCharactersFromSet:[NSCharacterSet whitespaceAndNewlineCharacterSet] intoString:&val];
                dict[[name lowercaseString]] = val ?: @"";
            }
        } else {
            dict[[name lowercaseString]] = @"true";
        }
    }
    return dict;
}

+ (LXPageDocument *)parseHTML:(NSString *)html
                      baseURL:(NSURL *)baseURL
                     settings:(LXSettings *)settings
{
    LXPageDocument *doc = [[LXPageDocument alloc] init];
    doc.url = baseURL;
    doc.rawHTML = html;

    if (!html || html.length == 0) {
        doc.cleanHTML = @"";
        doc.title = baseURL.host ?: @"Lynxie";
        return doc;
    }

    NSMutableString *outHTML = [NSMutableString stringWithCapacity:html.length / 2];
    NSMutableArray *links = [NSMutableArray array];
    NSUInteger linkIndex = 1;
    NSUInteger imageIndex = 0;

    NSMutableString *collectedStyles = [NSMutableString string];
    NSUInteger totalStyleLen = 0;

    NSString *extractedTitle = nil;
    NSUInteger len = html.length;
    NSUInteger idx = 0;

    // Fast state parser
    BOOL inScript = NO;
    BOOL inStyle = NO;
    BOOL inSvg = NO;
    BOOL inTitle = NO;
    NSMutableString *titleBuf = nil;
    NSMutableString *styleBuf = nil;

    BOOL inA = NO;
    NSMutableString *currentLinkText = nil;
    NSString *currentLinkHref = nil;

    NSCharacterSet *wsSet = [NSCharacterSet whitespaceAndNewlineCharacterSet];

    while (idx < len) {
        unichar ch = [html characterAtIndex:idx];

        // HTML Comment <!-- ... -->
        if (ch == '<' && idx + 3 < len &&
            [html characterAtIndex:idx+1] == '!' &&
            [html characterAtIndex:idx+2] == '-' &&
            [html characterAtIndex:idx+3] == '-') {
            NSRange endComment = [html rangeOfString:@"-->" options:0 range:NSMakeRange(idx + 4, len - (idx + 4))];
            if (endComment.location != NSNotFound) {
                idx = endComment.location + 3;
                continue;
            } else {
                break;
            }
        }

        if (ch == '<') {
            // Find end of tag
            NSRange tagEnd = [html rangeOfString:@">" options:0 range:NSMakeRange(idx + 1, len - (idx + 1))];
            if (tagEnd.location == NSNotFound) {
                break;
            }

            NSString *fullTag = [html substringWithRange:NSMakeRange(idx + 1, tagEnd.location - (idx + 1))];
            idx = tagEnd.location + 1;

            fullTag = [fullTag stringByTrimmingCharactersInSet:wsSet];
            if (fullTag.length == 0) continue;

            BOOL isClosing = [fullTag hasPrefix:@"/"];
            NSString *tagBody = isClosing ? [fullTag substringFromIndex:1] : fullTag;
            tagBody = [tagBody stringByTrimmingCharactersInSet:wsSet];

            // Separate tag name from attributes
            NSString *tagName = nil;
            NSString *attrStr = nil;
            NSRange spaceRange = [tagBody rangeOfCharacterFromSet:wsSet];
            if (spaceRange.location != NSNotFound) {
                tagName = [[tagBody substringToIndex:spaceRange.location] lowercaseString];
                attrStr = [tagBody substringFromIndex:spaceRange.location + 1];
            } else {
                tagName = [tagBody lowercaseString];
                attrStr = @"";
            }

            // Clean trailing '/' for self-closing tags like <br/> or <img />
            if ([tagName hasSuffix:@"/"]) {
                tagName = [tagName substringToIndex:tagName.length - 1];
            }

            // Handle script / style / svg blocks
            if ([tagName isEqualToString:@"script"]) {
                inScript = !isClosing;
                continue;
            }
            if ([tagName isEqualToString:@"style"]) {
                if (isClosing) {
                    inStyle = NO;
                    if (styleBuf.length > 0 && totalStyleLen < 30000) {
                        NSString *san = [self sanitizeCSS:styleBuf];
                        if (san.length > 0) {
                            [collectedStyles appendString:san];
                            [collectedStyles appendString:@"\n"];
                        }
                    }
                    styleBuf = nil;
                } else {
                    inStyle = YES;
                    styleBuf = [NSMutableString string];
                }
                continue;
            }
            if ([tagName isEqualToString:@"svg"]) {
                inSvg = !isClosing;
                continue;
            }
            if ([tagName isEqualToString:@"noscript"]) {
                continue;
            }

            if (inScript || inStyle || inSvg) {
                continue;
            }

            // Page title tag
            if ([tagName isEqualToString:@"title"]) {
                if (isClosing) {
                    inTitle = NO;
                    if (titleBuf.length > 0 && !extractedTitle) {
                        extractedTitle = [self decodeHTMLEntities:[titleBuf stringByTrimmingCharactersInSet:wsSet]];
                    }
                } else {
                    inTitle = YES;
                    titleBuf = [NSMutableString string];
                }
                continue;
            }

            // Reader Mode Filter: drop noisy elements
            NSDictionary *attrs = isClosing ? nil : parseTagAttributes(attrStr);
            if (settings.readerMode && !isClosing && attrs) {
                NSString *cls = attrs[@"class"] ?: @"";
                NSString *elemId = attrs[@"id"] ?: @"";
                NSString *ident = [[NSString stringWithFormat:@"%@ %@", cls, elemId] lowercaseString];
                if ([ident rangeOfString:@"cookie"].location != NSNotFound ||
                    [ident rangeOfString:@"banner"].location != NSNotFound ||
                    [ident rangeOfString:@"advert"].location != NSNotFound ||
                    [ident rangeOfString:@"popup"].location != NSNotFound ||
                    [ident rangeOfString:@"social-share"].location != NSNotFound) {
                    continue;
                }
            }

            // Handle Anchors <a>
            if ([tagName isEqualToString:@"a"]) {
                if (isClosing) {
                    if (inA) {
                        inA = NO;
                        if (currentLinkHref) {
                            LXLink *lnk = [LXLink linkWithIndex:linkIndex
                                                          title:currentLinkText
                                                        rawHref:currentLinkHref
                                                        baseURL:baseURL];
                            if (lnk.url) {
                                [links addObject:lnk];
                                linkIndex++;
                            }
                        }
                        [outHTML appendString:@"</a>"];
                        currentLinkHref = nil;
                        currentLinkText = nil;
                    }
                } else {
                    inA = YES;
                    currentLinkText = [NSMutableString string];
                    currentLinkHref = attrs[@"href"];
                    if (currentLinkHref.length > 0) {
                        NSURL *resolved = [[NSURL URLWithString:currentLinkHref relativeToURL:baseURL] absoluteURL];
                        NSString *hrefAttr = resolved ? resolved.absoluteString : currentLinkHref;
                        NSMutableString *aTag = [NSMutableString stringWithFormat:@"<a href=\"%@\"", hrefAttr];
                        NSString *cls = attrs[@"class"];
                        if (cls.length > 0) {
                            [aTag appendFormat:@" class=\"%@\"", cls];
                        }
                        NSString *sty = attrs[@"style"];
                        if (sty.length > 0) {
                            NSString *cleanStyle = [self sanitizeInlineStyle:sty];
                            if (cleanStyle.length > 0) {
                                [aTag appendFormat:@" style=\"%@\"", cleanStyle];
                            }
                        }
                        [aTag appendString:@">"];
                        [outHTML appendString:aTag];
                        if (settings.numberedLinks) {
                            [outHTML appendFormat:@"<span class=\"lx-num\">[%lu]</span>", (unsigned long)linkIndex];
                        }
                    } else {
                        [outHTML appendString:@"<a>"];
                    }
                }
                continue;
            }

            // Handle Images <img>
            if ([tagName isEqualToString:@"img"]) {
                NSString *src = attrs[@"src"];
                if (src.length == 0) src = attrs[@"data-src"];
                NSString *alt = attrs[@"alt"] ?: @"";
                alt = [self decodeHTMLEntities:alt];
                if (alt.length == 0) alt = @"Obrázek";

                if (src.length > 0) {
                    NSURL *imgURL = [[NSURL URLWithString:src relativeToURL:baseURL] absoluteURL];
                    NSString *imgURLStr = imgURL ? imgURL.absoluteString : src;

                    if (settings.imageMode == LXImageModeNone) {
                        [outHTML appendFormat:@" <i>[%@]</i> ", alt];
                    } else if (settings.imageMode == LXImageModeTapToLoad) {
                        NSString *imgID = [NSString stringWithFormat:@"lx_img_%lu", (unsigned long)imageIndex++];
                        NSString *escapedURL = (NSString *)CFBridgingRelease(
                            CFURLCreateStringByAddingPercentEscapes(
                                kCFAllocatorDefault,
                                (CFStringRef)imgURLStr,
                                NULL,
                                (CFStringRef)@":/?#[]@!$&'()*+,;=",
                                kCFStringEncodingUTF8
                            )
                        );
                        [outHTML appendFormat:@"<div id=\"%@\" class=\"lx-img-box\"><a href=\"lynxie-action://loadimage?id=%@&amp;url=%@\"><span class=\"lx-img-icon\">📷</span> [Obrázek: <i>%@</i> &mdash; Klepnutím načíst]</a></div>",
                         imgID, imgID, (escapedURL ?: @""), alt];
                    } else { // LXImageModeAlways
                        [outHTML appendFormat:@"<img src=\"%@\" alt=\"%@\" class=\"lx-img-rendered\" />",
                         imgURLStr, alt];
                    }
                }
                continue;
            }

            // Handle Forms & Inputs
            if ([tagName isEqualToString:@"form"]) {
                if (isClosing) {
                    [outHTML appendString:@"</form>"];
                } else {
                    NSString *action = attrs[@"action"] ?: @"";
                    NSURL *actURL = [[NSURL URLWithString:action relativeToURL:baseURL] absoluteURL];
                    NSString *method = [attrs[@"method"] uppercaseString] ?: @"GET";
                    [outHTML appendFormat:@"<form action=\"%@\" method=\"%@\">",
                     (actURL ? actURL.absoluteString : action), method];
                }
                continue;
            }
            if ([tagName isEqualToString:@"input"]) {
                NSString *type = [attrs[@"type"] lowercaseString] ?: @"text";
                NSString *name = attrs[@"name"] ?: @"";
                NSString *val = attrs[@"value"] ?: @"";
                NSString *placeholder = attrs[@"placeholder"] ?: @"";

                if ([type isEqualToString:@"submit"]) {
                    if (val.length == 0) val = @"Hledat";
                    [outHTML appendFormat:@"<input type=\"submit\" name=\"%@\" value=\"%@\" />",
                     name, val];
                } else if ([type isEqualToString:@"hidden"]) {
                    [outHTML appendFormat:@"<input type=\"hidden\" name=\"%@\" value=\"%@\" />",
                     name, val];
                } else {
                    [outHTML appendFormat:@"<input type=\"%@\" name=\"%@\" value=\"%@\" placeholder=\"%@\" />",
                     type, name, val, placeholder];
                }
                continue;
            }
            if ([tagName isEqualToString:@"button"]) {
                if (isClosing) [outHTML appendString:@"</button>"];
                else [outHTML appendString:@"<button type=\"submit\">"];
                continue;
            }

            // Allowed markup tags (preserving semantic structure and styling)
            NSSet *allowedTags = [NSSet setWithObjects:
                @"h1", @"h2", @"h3", @"h4", @"h5", @"h6",
                @"p", @"br", @"hr", @"blockquote",
                @"pre", @"code",
                @"b", @"strong", @"i", @"em", @"u", @"s", @"del", @"sup", @"sub",
                @"small", @"big", @"mark", @"abbr",
                @"ul", @"ol", @"li", @"dl", @"dt", @"dd",
                @"table", @"thead", @"tbody", @"tfoot", @"tr", @"th", @"td",
                @"div", @"span", @"font", @"center",
                @"section", @"article", @"header", @"footer", @"aside", @"nav", @"main",
                nil];

            if ([allowedTags containsObject:tagName]) {
                if (isClosing) {
                    [outHTML appendFormat:@"</%@>", tagName];
                } else {
                    if ([tagName isEqualToString:@"br"] || [tagName isEqualToString:@"hr"]) {
                        [outHTML appendFormat:@"<%@ />", tagName];
                    } else {
                        NSMutableString *tagOpen = [NSMutableString stringWithFormat:@"<%@ ", tagName];
                        NSString *tagCls = attrs[@"class"];
                        if (tagCls.length > 0) {
                            [tagOpen appendFormat:@"class=\"%@\" ", tagCls];
                        }
                        NSString *tagSty = attrs[@"style"];
                        if (tagSty.length > 0) {
                            NSString *cleanStyle = [self sanitizeInlineStyle:tagSty];
                            if (cleanStyle.length > 0) {
                                [tagOpen appendFormat:@"style=\"%@\" ", cleanStyle];
                            }
                        }
                        // Presentation attributes
                        NSArray *presAttrs = @[@"align", @"valign", @"bgcolor", @"color", @"border", @"width", @"height", @"cellpadding", @"cellspacing", @"colspan", @"rowspan", @"size", @"face"];
                        for (NSString *pa in presAttrs) {
                            NSString *val = attrs[pa];
                            if (val.length > 0) {
                                [tagOpen appendFormat:@"%@=\"%@\" ", pa, val];
                            }
                        }
                        NSString *trimmed = [tagOpen stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
                        [outHTML appendFormat:@"%@>", trimmed];
                    }
                }
                continue;
            }
            continue;
        }

        // Collecting style CSS
        if (inStyle) {
            if (totalStyleLen < 30000) {
                [styleBuf appendFormat:@"%C", ch];
                totalStyleLen++;
            }
            idx++;
            continue;
        }

        // Inside ignored blocks
        if (inScript || inSvg) {
            idx++;
            continue;
        }

        // Collecting title text
        if (inTitle) {
            [titleBuf appendFormat:@"%C", ch];
            idx++;
            continue;
        }

        // Collecting regular text
        [outHTML appendFormat:@"%C", ch];
        if (inA) {
            [currentLinkText appendFormat:@"%C", ch];
        }
        idx++;
    }

    doc.embeddedCSS = (collectedStyles.length > 0) ? collectedStyles : nil;
    doc.cleanHTML = outHTML;
    doc.links = links;
    doc.title = extractedTitle ?: (baseURL.host ?: @"Lynxie");
    doc.plainText = [self stripHTMLTags:outHTML];

    return doc;
}

@end
