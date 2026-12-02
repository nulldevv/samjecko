#import "LXPageDocument.h"
#import "LXCommon.h"

@implementation LXPageDocument

- (instancetype)init
{
    self = [super init];
    if (self) {
        _links = [NSArray array];
        _timestamp = [NSDate date];
        _statusCode = 200;
    }
    return self;
}

- (NSString *)formattedDataSavings
{
    if (_originalBytes == 0 || _downloadedBytes >= _originalBytes) {
        return @"0%";
    }
    double saved = (double)(_originalBytes - _downloadedBytes) / (double)_originalBytes * 100.0;
    return [NSString stringWithFormat:@"%.1f%%", saved];
}

- (NSString *)summaryBadge
{
    return [NSString stringWithFormat:@"%@ | -%@ | %@",
            LXFormatBytes(_downloadedBytes),
            [self formattedDataSavings],
            LXFormatDuration(_loadDuration)];
}

- (NSString *)renderedHTMLWithCSS:(NSString *)cssString bodyClass:(NSString *)bodyClass
{
    NSMutableString *html = [NSMutableString string];
    [html appendString:@"<!DOCTYPE html><html><head><meta charset=\"utf-8\">"];
    [html appendString:@"<meta name=\"viewport\" content=\"width=device-width, initial-scale=1.0, maximum-scale=2.0\">"];
    if (self.title.length > 0) {
        NSString *safeTitle = [self.title stringByReplacingOccurrencesOfString:@"<" withString:@"&lt;"];
        safeTitle = [safeTitle stringByReplacingOccurrencesOfString:@">" withString:@"&gt;"];
        [html appendFormat:@"<title>%@</title>", safeTitle];
    }
    if (cssString.length > 0) {
        [html appendFormat:@"<style id=\"lx-reader-css\">%@</style>", cssString];
    }
    if (self.embeddedCSS.length > 0) {
        [html appendFormat:@"<style id=\"lx-page-css\">%@</style>", self.embeddedCSS];
    }
    [html appendString:@"</head><body"];
    if (bodyClass.length > 0) {
        [html appendFormat:@" class=\"%@\"", bodyClass];
    }
    [html appendString:@">"];

    // Header with Page Title & Host
    NSString *host = self.url.host ?: @"";
    [html appendFormat:@"<div class=\"lx-header\"><b>%@</b> &bull; %@</div>",
     (self.title.length > 0 ? self.title : host), host];

    // Clean Content
    if (self.cleanHTML.length > 0) {
        [html appendString:self.cleanHTML];
    } else {
        [html appendString:@"<p><i>(Žádný čitelný obsah)</i></p>"];
    }

    [html appendString:@"</body></html>"];
    return html;
}

@end
