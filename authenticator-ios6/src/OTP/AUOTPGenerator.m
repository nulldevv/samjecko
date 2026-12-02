#import "AUOTPGenerator.h"
#import <CommonCrypto/CommonHMAC.h>

@implementation AUOTPGenerator

+ (NSString *)generateCodeWithSecretData:(NSData *)secretData
                                 counter:(uint64_t)counter
                               algorithm:(AUAlgorithm)algorithm
                                  digits:(NSUInteger)digits {
    if (!secretData || secretData.length == 0) return @"";
    if (digits != 8) digits = 6;

    CCHmacAlgorithm hmacAlg = kCCHmacAlgSHA1;
    size_t digestLen = CC_SHA1_DIGEST_LENGTH;

    switch (algorithm) {
        case AUAlgorithmSHA256:
            hmacAlg = kCCHmacAlgSHA256;
            digestLen = CC_SHA256_DIGEST_LENGTH;
            break;
        case AUAlgorithmSHA512:
            hmacAlg = kCCHmacAlgSHA512;
            digestLen = CC_SHA512_DIGEST_LENGTH;
            break;
        case AUAlgorithmMD5:
            hmacAlg = kCCHmacAlgMD5;
            digestLen = CC_MD5_DIGEST_LENGTH;
            break;
        case AUAlgorithmSHA1:
        default:
            hmacAlg = kCCHmacAlgSHA1;
            digestLen = CC_SHA1_DIGEST_LENGTH;
            break;
    }

    uint64_t counterBig = OSSwapHostToBigInt64(counter);
    unsigned char hash[CC_SHA512_DIGEST_LENGTH];

    CCHmac(hmacAlg, [secretData bytes], [secretData length], &counterBig, sizeof(counterBig), hash);

    int offset = hash[digestLen - 1] & 0x0F;
    uint32_t truncated = ((hash[offset] & 0x7F) << 24)
                       | ((hash[offset + 1] & 0xFF) << 16)
                       | ((hash[offset + 2] & 0xFF) << 8)
                       | (hash[offset + 3] & 0xFF);

    uint32_t modulo = (digits == 8) ? 100000000 : 1000000;
    uint32_t pinValue = truncated % modulo;

    if (digits == 8) {
        return [NSString stringWithFormat:@"%08u", pinValue];
    } else {
        return [NSString stringWithFormat:@"%06u", pinValue];
    }
}

+ (NSString *)generateTOTPWithSecretData:(NSData *)secretData
                               timestamp:(uint64_t)timestamp
                                  period:(NSUInteger)period
                               algorithm:(AUAlgorithm)algorithm
                                  digits:(NSUInteger)digits {
    if (period == 0) period = 30;
    uint64_t counter = timestamp / period;
    return [self generateCodeWithSecretData:secretData counter:counter algorithm:algorithm digits:digits];
}

+ (NSString *)formatCode:(NSString *)rawCode {
    if (!rawCode || rawCode.length == 0) return @"";
    if (rawCode.length == 6) {
        return [NSString stringWithFormat:@"%@ %@", [rawCode substringToIndex:3], [rawCode substringFromIndex:3]];
    } else if (rawCode.length == 8) {
        return [NSString stringWithFormat:@"%@ %@", [rawCode substringToIndex:4], [rawCode substringFromIndex:4]];
    }
    return rawCode;
}

@end
