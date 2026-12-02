#import <Foundation/Foundation.h>

extern NSString * const kDLLanguageDidChangeNotification;

#define DLLocalized(key) [DLLocalization stringForKey:(key)]

@interface DLLocalization : NSObject

+ (NSString *)currentUILanguageCode;
+ (NSString *)stringForKey:(NSString *)key;

// Complete catalog of Duolingo interface ("I speak...") languages
+ (NSArray *)allFromLanguages;

// Complete catalog of all 43+ Duolingo target ("I want to learn...") languages
+ (NSArray *)allLearningLanguagesForFromLanguage:(NSString *)fromLang;

// Localized language name in the current UI language
+ (NSString *)localizedLanguageNameForCode:(NSString *)code;
+ (NSString *)nativeLanguageNameForCode:(NSString *)code;

// Live Duolingo supported_directions merge
+ (void)updateSupportedDirections:(NSDictionary *)directions;
+ (BOOL)isDirectionNativelySupportedFrom:(NSString *)fromLang learning:(NSString *)learningLang;

@end
