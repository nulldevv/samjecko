#import <Foundation/Foundation.h>
#import "AUAccount.h"

@interface AUURIParser : NSObject

+ (AUAccount *)accountFromOTPAuthURL:(NSURL *)url;
+ (AUAccount *)accountFromOTPAuthURLString:(NSString *)urlString;

// Parses any mixed text (Google Migration, single URI, multiple URIs line-by-line, or JSON)
+ (NSArray<AUAccount *> *)parseAccountsFromText:(NSString *)text error:(NSError **)error;

@end
