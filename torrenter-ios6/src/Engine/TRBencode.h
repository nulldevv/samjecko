#import <Foundation/Foundation.h>

@interface TRBencode : NSObject

// Decodes bencoded data into NSDictionary, NSArray, NSString/NSData, or NSNumber
+ (id)decodeData:(NSData *)data error:(NSError **)error;
+ (id)decodeData:(NSData *)data consumedBytes:(NSUInteger *)outConsumed error:(NSError **)error;

// Extracts raw bytes of dictionary value for key (e.g. key @"info" to get exact info dictionary slice)
+ (NSData *)extractRawDictionaryValueForKey:(NSString *)targetKey fromData:(NSData *)data;

// Encodes Foundation objects into Bencoded NSData
+ (NSData *)encodeObject:(id)object error:(NSError **)error;

@end
