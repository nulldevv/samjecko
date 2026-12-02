#import <Foundation/Foundation.h>

@interface AUBase32 : NSObject

+ (NSData *)decodeString:(NSString *)base32String;
+ (NSString *)encodeData:(NSData *)data;

@end
