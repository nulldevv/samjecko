#import <Foundation/Foundation.h>
#import "LXPageDocument.h"
#import "LXSettings.h"

@interface LXHTMLParser : NSObject

+ (LXPageDocument *)parseHTML:(NSString *)html
                      baseURL:(NSURL *)baseURL
                     settings:(LXSettings *)settings;

+ (NSString *)decodeHTMLEntities:(NSString *)text;
+ (NSString *)stripHTMLTags:(NSString *)html;
+ (NSString *)sanitizeCSS:(NSString *)css;
+ (NSString *)sanitizeInlineStyle:(NSString *)style;

@end
