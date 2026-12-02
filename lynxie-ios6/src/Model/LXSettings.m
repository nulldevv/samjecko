#import "LXSettings.h"
#import "LXCommon.h"

static NSString * const kImageModeKey     = @"LXImageMode";
static NSString * const kThemeKey         = @"LXTheme";
static NSString * const kFontSizeKey      = @"LXFontSize";
static NSString * const kFontFamilyKey    = @"LXFontFamily";
static NSString * const kNumberedLinksKey = @"LXNumberedLinks";
static NSString * const kReaderModeKey    = @"LXReaderMode";
static NSString * const kSearchEngineKey  = @"LXSearchEngine";
static NSString * const kUserAgentKey     = @"LXUserAgent";

@implementation LXSettings

+ (instancetype)sharedSettings
{
    static LXSettings *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[LXSettings alloc] init];
    });
    return instance;
}

- (instancetype)init
{
    self = [super init];
    if (self) {
        NSUserDefaults *defs = [NSUserDefaults standardUserDefaults];
        if ([defs objectForKey:kImageModeKey]) {
            _imageMode = (LXImageMode)[defs integerForKey:kImageModeKey];
        } else {
            _imageMode = LXImageModeTapToLoad; // default to tap-to-load for great balance
        }

        if ([defs objectForKey:kThemeKey]) {
            _theme = (LXTheme)[defs integerForKey:kThemeKey];
        } else {
            _theme = LXThemePaper;
        }

        if ([defs objectForKey:kFontSizeKey]) {
            _fontSize = (LXFontSize)[defs integerForKey:kFontSizeKey];
        } else {
            _fontSize = LXFontSizeMedium;
        }

        if ([defs objectForKey:kFontFamilyKey]) {
            _fontFamily = (LXFontFamily)[defs integerForKey:kFontFamilyKey];
        } else {
            _fontFamily = LXFontFamilySystem;
        }

        if ([defs objectForKey:kNumberedLinksKey]) {
            _numberedLinks = [defs boolForKey:kNumberedLinksKey];
        } else {
            _numberedLinks = NO;
        }

        if ([defs objectForKey:kReaderModeKey]) {
            _readerMode = [defs boolForKey:kReaderModeKey];
        } else {
            _readerMode = YES; // Reader mode by default strips modern noise
        }

        if ([defs objectForKey:kSearchEngineKey]) {
            _searchEngine = (LXSearchEngine)[defs integerForKey:kSearchEngineKey];
        } else {
            _searchEngine = LXSearchDuckDuckGoLite;
        }

        if ([defs objectForKey:kUserAgentKey]) {
            _userAgent = (LXUserAgent)[defs integerForKey:kUserAgentKey];
        } else {
            _userAgent = LXUserAgentLynxie;
        }
    }
    return self;
}

- (void)save
{
    NSUserDefaults *defs = [NSUserDefaults standardUserDefaults];
    [defs setInteger:_imageMode forKey:kImageModeKey];
    [defs setInteger:_theme forKey:kThemeKey];
    [defs setInteger:_fontSize forKey:kFontSizeKey];
    [defs setInteger:_fontFamily forKey:kFontFamilyKey];
    [defs setBool:_numberedLinks forKey:kNumberedLinksKey];
    [defs setBool:_readerMode forKey:kReaderModeKey];
    [defs setInteger:_searchEngine forKey:kSearchEngineKey];
    [defs setInteger:_userAgent forKey:kUserAgentKey];
    [defs synchronize];

    [[NSNotificationCenter defaultCenter] postNotificationName:LXSettingsDidChangeNotification object:self];
}

- (NSString *)userAgentString
{
    switch (_userAgent) {
        case LXUserAgentLynx:
            return @"Lynx/2.9.0dev.12 libwww-FM/2.14 SSL-MM/1.4.1";
        case LXUserAgentSafari:
            return @"Mozilla/5.0 (iPhone; CPU iPhone OS 6_1_3 like Mac OS X) AppleWebKit/536.26 (KHTML, like Gecko) Version/6.0 Mobile/10B329 Safari/8536.25";
        case LXUserAgentChrome:
            return @"Mozilla/5.0 (Linux; Android 14; Mobile) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/125.0.6422.165 Mobile Safari/537.36";
        case LXUserAgentLynxie:
        default:
            return @"Lynxie/1.0 (iOS; Text/GSM; rv:1.0)";
    }
}

- (NSString *)bodyCSSClass
{
    NSMutableString *classes = [NSMutableString string];
    switch (_theme) {
        case LXThemeNight: [classes appendString:@"theme-night "]; break;
        case LXThemeGreen: [classes appendString:@"theme-green "]; break;
        case LXThemeAmber: [classes appendString:@"theme-amber "]; break;
        case LXThemePaper:
        default: [classes appendString:@"theme-paper "]; break;
    }

    switch (_fontSize) {
        case LXFontSizeSmall:  [classes appendString:@"size-small "]; break;
        case LXFontSizeLarge:  [classes appendString:@"size-large "]; break;
        case LXFontSizeXLarge: [classes appendString:@"size-xlarge "]; break;
        case LXFontSizeMedium:
        default: [classes appendString:@"size-medium "]; break;
    }

    switch (_fontFamily) {
        case LXFontFamilySerif: [classes appendString:@"font-serif "]; break;
        case LXFontFamilyMono:  [classes appendString:@"font-mono "]; break;
        case LXFontFamilySystem:
        default: break;
    }

    return [classes stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
}

- (NSURL *)searchURLForQuery:(NSString *)query
{
    NSString *encoded = [query stringByAddingPercentEscapesUsingEncoding:NSUTF8StringEncoding];
    NSString *base = nil;
    switch (_searchEngine) {
        case LXSearchFrogFind:
            base = @"http://frogfind.com/?q=";
            break;
        case LXSearchWiby:
            base = @"https://wiby.me/?q=";
            break;
        case LXSearchWikipedia:
            base = @"https://en.m.wikipedia.org/w/index.php?search=";
            break;
        case LXSearchGoogleLite:
            base = @"https://www.google.com/search?q=";
            break;
        case LXSearchDuckDuckGoLite:
        default:
            base = @"https://html.duckduckgo.com/html/?q=";
            break;
    }
    return [NSURL URLWithString:[base stringByAppendingString:encoded]];
}

@end
