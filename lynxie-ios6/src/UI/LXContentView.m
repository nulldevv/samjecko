#import "LXContentView.h"
#import "LXSettings.h"
#import "LXCommon.h"
#import "NKNet.h"

@interface LXContentView () <UIWebViewDelegate, UIGestureRecognizerDelegate> {
    UIWebView *_webView;
    NSString *_readerCSS;
    LXPageDocument *_document;
    UILongPressGestureRecognizer *_longPressGesture;
}
@end

@implementation LXContentView

@synthesize webView = _webView;
@synthesize document = _document;

- (instancetype)initWithFrame:(CGRect)frame
{
    self = [super initWithFrame:frame];
    if (self) {
        self.backgroundColor = [UIColor whiteColor];

        _webView = [[UIWebView alloc] initWithFrame:self.bounds];
        _webView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        _webView.delegate = self;
        _webView.scalesPageToFit = YES;
        _webView.dataDetectorTypes = UIDataDetectorTypeNone;
        _webView.opaque = NO;
        _webView.backgroundColor = [UIColor clearColor];

        // Disable rubber band bounce background bleed
        if ([_webView respondsToSelector:@selector(scrollView)]) {
            _webView.scrollView.decelerationRate = UIScrollViewDecelerationRateNormal;
        }

        [self addSubview:_webView];

        // Load reader.css
        NSString *cssPath = [[NSBundle mainBundle] pathForResource:@"reader" ofType:@"css"];
        if (cssPath) {
            _readerCSS = [NSString stringWithContentsOfFile:cssPath encoding:NSUTF8StringEncoding error:NULL];
        }

        // Long press for context menu
        _longPressGesture = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(handleLongPress:)];
        _longPressGesture.delegate = self;
        _longPressGesture.minimumPressDuration = 0.6;
        [_webView addGestureRecognizer:_longPressGesture];

        [[NSNotificationCenter defaultCenter] addObserver:self
                                                 selector:@selector(refreshAppearance)
                                                     name:LXSettingsDidChangeNotification
                                                   object:nil];
    }
    return self;
}

- (void)dealloc
{
    [[NSNotificationCenter defaultCenter] removeObserver:self];
    _webView.delegate = nil;
}

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gestureRecognizer shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)otherGestureRecognizer
{
    return YES;
}

- (void)displayDocument:(LXPageDocument *)document
{
    _document = document;
    if (!document) {
        [_webView loadHTMLString:@"" baseURL:nil];
        return;
    }

    LXSettings *settings = [LXSettings sharedSettings];
    NSString *bodyClass = [settings bodyCSSClass];
    NSString *rendered = [document renderedHTMLWithCSS:_readerCSS bodyClass:bodyClass];

    NSURL *baseURL = document.url ?: [NSURL URLWithString:@"about:blank"];
    [_webView loadHTMLString:rendered baseURL:baseURL];
}

- (void)refreshAppearance
{
    if (_document) {
        [self displayDocument:_document];
    }
}

- (void)replaceImagePlaceholderWithID:(NSString *)imageID url:(NSURL *)url data:(NSData *)data mimeType:(NSString *)mimeType
{
    if (!_document || !data) return;

    NSString *b64 = NKBase64(data);
    NSString *dataURI = [NSString stringWithFormat:@"data:%@;base64,%@", (mimeType ?: @"image/jpeg"), b64];

    // 1. Live DOM replacement without reloading the page:
    // Seamlessly swap the placeholder element without resetting scroll position or user state!
    if (imageID.length > 0) {
        NSString *escapedDataURI = [dataURI stringByReplacingOccurrencesOfString:@"'" withString:@"\\'"];
        NSString *js = [NSString stringWithFormat:
            @"(function(){"
            @"  var el = document.getElementById('%@');"
            @"  if (el) {"
            @"    el.className = 'lx-img-box-loaded';"
            @"    el.innerHTML = '<img src=\\'%@\\' class=\\'lx-img-rendered\\' />';"
            @"  }"
            @"})()", imageID, escapedDataURI];
        [_webView stringByEvaluatingJavaScriptFromString:js];

        // 2. Also update cleanHTML so if appearance/theme refreshes, the loaded image remains
        if (_document.cleanHTML.length > 0) {
            NSString *tagNeedle = [NSString stringWithFormat:@"id=\"%@\"", imageID];
            NSRange needleRange = [_document.cleanHTML rangeOfString:tagNeedle];
            if (needleRange.location != NSNotFound) {
                NSRange divStart = [_document.cleanHTML rangeOfString:@"<div" options:NSBackwardsSearch range:NSMakeRange(0, needleRange.location)];
                if (divStart.location != NSNotFound) {
                    NSRange divEnd = [_document.cleanHTML rangeOfString:@"</div>" options:0 range:NSMakeRange(needleRange.location, _document.cleanHTML.length - needleRange.location)];
                    if (divEnd.location != NSNotFound) {
                        NSRange fullRange = NSMakeRange(divStart.location, (divEnd.location + divEnd.length) - divStart.location);
                        NSString *newBlock = [NSString stringWithFormat:@"<div id=\"%@\" class=\"lx-img-box-loaded\"><img src=\"%@\" class=\"lx-img-rendered\" /></div>", imageID, dataURI];
                        NSMutableString *mut = [_document.cleanHTML mutableCopy];
                        [mut replaceCharactersInRange:fullRange withString:newBlock];
                        _document.cleanHTML = mut;
                        return;
                    }
                }
            }
        }
    }

    // Fallback: URL replacement
    [self replaceImagePlaceholderURL:url withBase64Data:data mimeType:mimeType];
}

- (void)replaceImagePlaceholderURL:(NSURL *)url withBase64Data:(NSData *)data mimeType:(NSString *)mimeType
{
    if (!_document || !url || !data) return;

    NSString *b64 = NKBase64(data);
    NSString *dataURI = [NSString stringWithFormat:@"data:%@;base64,%@", (mimeType ?: @"image/jpeg"), b64];
    NSString *targetImg = [NSString stringWithFormat:@"<img src=\"%@\" class=\"lx-img-rendered\" />", dataURI];

    // Find placeholder and replace
    NSString *urlEnc = [url.absoluteString stringByAddingPercentEscapesUsingEncoding:NSUTF8StringEncoding];
    NSString *searchSnippet = [NSString stringWithFormat:@"lynxie-action:loadimage?url=%@", urlEnc];

    NSRange range = [_document.cleanHTML rangeOfString:searchSnippet];
    if (range.location != NSNotFound) {
        // Find surrounding div
        NSRange startBox = [_document.cleanHTML rangeOfString:@"<div class=\"lx-img-box\">" options:NSBackwardsSearch range:NSMakeRange(0, range.location)];
        if (startBox.location != NSNotFound) {
            NSRange endBox = [_document.cleanHTML rangeOfString:@"</div>" options:0 range:NSMakeRange(range.location, _document.cleanHTML.length - range.location)];
            if (endBox.location != NSNotFound) {
                NSRange fullBox = NSMakeRange(startBox.location, (endBox.location + endBox.length) - startBox.location);
                NSMutableString *mut = [_document.cleanHTML mutableCopy];
                [mut replaceCharactersInRange:fullBox withString:targetImg];
                _document.cleanHTML = mut;
                [self displayDocument:_document];
                return;
            }
        }
    }

    // Fallback: replace any mention of the URL
    if ([_document.cleanHTML rangeOfString:url.absoluteString].location != NSNotFound) {
        NSMutableString *mut = [_document.cleanHTML mutableCopy];
        [mut replaceOccurrencesOfString:url.absoluteString withString:dataURI options:0 range:NSMakeRange(0, mut.length)];
        _document.cleanHTML = mut;
        [self displayDocument:_document];
    }
}

#pragma mark - UIWebViewDelegate

- (BOOL)webView:(UIWebView *)webView shouldStartLoadWithRequest:(NSURLRequest *)request navigationType:(UIWebViewNavigationType)navigationType
{
    NSURL *reqURL = request.URL;
    NSString *scheme = [reqURL.scheme lowercaseString];

    if ([scheme isEqualToString:@"about"]) {
        return YES; // Allow initial blank load
    }

    // Intercept custom Lynxie actions
    if ([scheme isEqualToString:@"lynxie-action"]) {
        NSString *action = reqURL.host;
        NSString *queryString = reqURL.query;

        if (action.length == 0 && reqURL.resourceSpecifier.length > 0) {
            NSArray *parts = [reqURL.resourceSpecifier componentsSeparatedByString:@"?"];
            action = parts.firstObject;
            if (parts.count > 1) {
                queryString = parts[1];
            }
        }

        if ([action isEqualToString:@"loadimage"]) {
            NSMutableDictionary *params = [NSMutableDictionary dictionary];
            if (queryString.length > 0) {
                NSArray *pairs = [queryString componentsSeparatedByString:@"&"];
                for (NSString *p in pairs) {
                    NSArray *kv = [p componentsSeparatedByString:@"="];
                    if (kv.count == 2) {
                        NSString *k = kv[0];
                        NSString *v = [kv[1] stringByReplacingPercentEscapesUsingEncoding:NSUTF8StringEncoding];
                        if (k.length > 0 && v) {
                            params[k] = v;
                        }
                    }
                }
            }

            NSString *imgID = params[@"id"];
            NSString *targetStr = params[@"url"];
            if (targetStr.length > 0) {
                NSURL *targetURL = [NSURL URLWithString:targetStr];
                if ([self.delegate respondsToSelector:@selector(contentView:didRequestLoadImageWithID:url:)]) {
                    [self.delegate contentView:self didRequestLoadImageWithID:imgID url:targetURL];
                } else if ([self.delegate respondsToSelector:@selector(contentView:didRequestLoadImageURL:)]) {
                    [self.delegate contentView:self didRequestLoadImageURL:targetURL];
                }
            }
            return NO;
        }

        if ([action isEqualToString:@"submitform"]) {
            // Form action submitted
            return NO;
        }
        return NO;
    }

    // Intercept web link clicks and form submissions
    if ([scheme isEqualToString:@"http"] || [scheme isEqualToString:@"https"]) {
        if (navigationType == UIWebViewNavigationTypeFormSubmitted) {
            if ([request.HTTPMethod isEqualToString:@"POST"] && request.HTTPBody.length > 0) {
                NSString *bodyStr = [[NSString alloc] initWithData:request.HTTPBody encoding:NSUTF8StringEncoding];
                NSMutableDictionary *fields = [NSMutableDictionary dictionary];
                NSArray *pairs = [bodyStr componentsSeparatedByString:@"&"];
                for (NSString *p in pairs) {
                    NSArray *kv = [p componentsSeparatedByString:@"="];
                    if (kv.count == 2) {
                        NSString *k = [kv[0] stringByReplacingPercentEscapesUsingEncoding:NSUTF8StringEncoding];
                        NSString *v = [kv[1] stringByReplacingPercentEscapesUsingEncoding:NSUTF8StringEncoding];
                        fields[k] = v;
                    }
                }
                if ([self.delegate respondsToSelector:@selector(contentView:didSubmitFormAction:method:fields:)]) {
                    [self.delegate contentView:self didSubmitFormAction:reqURL.absoluteString method:@"POST" fields:fields];
                }
                return NO;
            } else {
                if ([self.delegate respondsToSelector:@selector(contentView:didSelectLinkURL:)]) {
                    [self.delegate contentView:self didSelectLinkURL:reqURL];
                }
                return NO;
            }
        }

        if (navigationType == UIWebViewNavigationTypeLinkClicked || navigationType == UIWebViewNavigationTypeOther) {
            // If it's a subresource request inside the page (none should exist except data URIs)
            if ([request.URL isEqual:_document.url]) {
                return YES;
            }

            if ([self.delegate respondsToSelector:@selector(contentView:didSelectLinkURL:)]) {
                [self.delegate contentView:self didSelectLinkURL:reqURL];
            }
            return NO;
        }
    }

    return YES;
}

#pragma mark - Long Press Handling

- (void)handleLongPress:(UILongPressGestureRecognizer *)gesture
{
    if (gesture.state == UIGestureRecognizerStateBegan) {
        CGPoint pt = [gesture locationInView:_webView];
        // Query elements under point using document.elementFromPoint
        NSString *js = [NSString stringWithFormat:
                        @"(function() {"
                        @"  var elem = document.elementFromPoint(%f, %f);"
                        @"  while (elem && elem.tagName !== 'A') { elem = elem.parentElement; }"
                        @"  return elem ? elem.href : '';"
                        @"})();", pt.x, pt.y];
        NSString *href = [_webView stringByEvaluatingJavaScriptFromString:js];
        if (href.length > 0) {
            NSURL *url = [NSURL URLWithString:href];
            if ([self.delegate respondsToSelector:@selector(contentView:didLongPressLinkURL:)]) {
                [self.delegate contentView:self didLongPressLinkURL:url];
            }
        }
    }
}

@end
