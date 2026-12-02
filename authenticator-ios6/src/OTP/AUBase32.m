#import "AUBase32.h"

static const char kBase32Alphabet[] = "ABCDEFGHIJKLMNOPQRSTUVWXYZ234567";

@implementation AUBase32

+ (NSData *)decodeString:(NSString *)base32String {
    if (!base32String || base32String.length == 0) return nil;

    NSString *cleaned = [[base32String uppercaseString] stringByReplacingOccurrencesOfString:@" " withString:@""];
    cleaned = [cleaned stringByReplacingOccurrencesOfString:@"-" withString:@""];
    cleaned = [cleaned stringByReplacingOccurrencesOfString:@"=" withString:@""];

    const char *chars = [cleaned UTF8String];
    size_t len = strlen(chars);
    if (len == 0) return nil;

    NSMutableData *result = [NSMutableData dataWithCapacity:(len * 5) / 8];
    uint32_t buffer = 0;
    int bitsLeft = 0;

    for (size_t i = 0; i < len; i++) {
        char c = chars[i];
        int val = -1;
        if (c >= 'A' && c <= 'Z') {
            val = c - 'A';
        } else if (c >= '2' && c <= '7') {
            val = c - '2' + 26;
        }

        if (val < 0) {
            // Invalid base32 character encountered, ignore or skip
            continue;
        }

        buffer = (buffer << 5) | (val & 0x1F);
        bitsLeft += 5;

        if (bitsLeft >= 8) {
            uint8_t byte = (uint8_t)((buffer >> (bitsLeft - 8)) & 0xFF);
            [result appendBytes:&byte length:1];
            bitsLeft -= 8;
        }
    }

    return result;
}

+ (NSString *)encodeData:(NSData *)data {
    if (!data || data.length == 0) return @"";

    const uint8_t *bytes = (const uint8_t *)[data bytes];
    size_t len = [data length];

    NSMutableString *result = [NSMutableString string];
    uint32_t buffer = 0;
    int bitsLeft = 0;

    for (size_t i = 0; i < len; i++) {
        buffer = (buffer << 8) | bytes[i];
        bitsLeft += 8;

        while (bitsLeft >= 5) {
            int index = (buffer >> (bitsLeft - 5)) & 0x1F;
            [result appendFormat:@"%c", kBase32Alphabet[index]];
            bitsLeft -= 5;
        }
    }

    if (bitsLeft > 0) {
        int index = (buffer << (5 - bitsLeft)) & 0x1F;
        [result appendFormat:@"%c", kBase32Alphabet[index]];
    }

    return result;
}

@end
