#import <Foundation/Foundation.h>

typedef NS_ENUM(NSInteger, LXImageMode) {
    LXImageModeNone = 0,
    LXImageModeTapToLoad = 1,
    LXImageModeAlways = 2
};

typedef NS_ENUM(NSInteger, LXTheme) {
    LXThemePaper = 0,
    LXThemeNight = 1,
    LXThemeGreen = 2,
    LXThemeAmber = 3
};

typedef NS_ENUM(NSInteger, LXFontSize) {
    LXFontSizeSmall = 0,
    LXFontSizeMedium = 1,
    LXFontSizeLarge = 2,
    LXFontSizeXLarge = 3
};

typedef NS_ENUM(NSInteger, LXFontFamily) {
    LXFontFamilySystem = 0,
    LXFontFamilySerif = 1,
    LXFontFamilyMono = 2
};

typedef NS_ENUM(NSInteger, LXSearchEngine) {
    LXSearchDuckDuckGoLite = 0,
    LXSearchFrogFind = 1,
    LXSearchWiby = 2,
    LXSearchWikipedia = 3,
    LXSearchGoogleLite = 4
};

typedef NS_ENUM(NSInteger, LXUserAgent) {
    LXUserAgentLynxie = 0,
    LXUserAgentLynx = 1,
    LXUserAgentSafari = 2,
    LXUserAgentChrome = 3
};

@interface LXSettings : NSObject

+ (instancetype)sharedSettings;

@property (nonatomic, assign) LXImageMode imageMode;
@property (nonatomic, assign) LXTheme theme;
@property (nonatomic, assign) LXFontSize fontSize;
@property (nonatomic, assign) LXFontFamily fontFamily;
@property (nonatomic, assign) BOOL numberedLinks;
@property (nonatomic, assign) BOOL readerMode;
@property (nonatomic, assign) LXSearchEngine searchEngine;
@property (nonatomic, assign) LXUserAgent userAgent;

- (NSString *)userAgentString;
- (NSString *)bodyCSSClass;
- (NSURL *)searchURLForQuery:(NSString *)query;

- (void)save;

@end
