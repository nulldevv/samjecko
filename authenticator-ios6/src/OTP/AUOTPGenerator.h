#import <Foundation/Foundation.h>
#import "AUAccount.h"

@interface AUOTPGenerator : NSObject

+ (NSString *)generateCodeWithSecretData:(NSData *)secretData
                                 counter:(uint64_t)counter
                               algorithm:(AUAlgorithm)algorithm
                                  digits:(NSUInteger)digits;

+ (NSString *)generateTOTPWithSecretData:(NSData *)secretData
                               timestamp:(uint64_t)timestamp
                                  period:(NSUInteger)period
                               algorithm:(AUAlgorithm)algorithm
                                  digits:(NSUInteger)digits;

+ (NSString *)formatCode:(NSString *)rawCode;

@end
