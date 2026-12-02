#import "AUAccount.h"
#import "AUBase32.h"
#import "AUOTPGenerator.h"

@implementation AUAccount

+ (instancetype)accountWithSecret:(NSString *)secret
                             name:(NSString *)name
                           issuer:(NSString *)issuer {
    AUAccount *acc = [[self alloc] init];
    acc.uniqueId = [[NSProcessInfo processInfo] globallyUniqueString];
    acc.secret = secret;
    acc.name = name;
    acc.issuer = issuer;
    acc.type = AUAccountTypeTOTP;
    acc.algorithm = AUAlgorithmSHA1;
    acc.digits = 6;
    acc.period = 30;
    acc.counter = 0;
    acc.createdAt = [NSDate date];
    return acc;
}

- (id)copyWithZone:(NSZone *)zone {
    AUAccount *copy = [[[self class] allocWithZone:zone] init];
    copy.uniqueId = self.uniqueId;
    copy.name = self.name;
    copy.issuer = self.issuer;
    copy.secret = self.secret;
    copy.type = self.type;
    copy.algorithm = self.algorithm;
    copy.digits = self.digits;
    copy.period = self.period;
    copy.counter = self.counter;
    copy.createdAt = self.createdAt;
    copy.lastHOTPCode = self.lastHOTPCode;
    return copy;
}

- (instancetype)initWithDictionary:(NSDictionary *)dict {
    self = [super init];
    if (self) {
        self.uniqueId = dict[@"id"] ?: [[NSProcessInfo processInfo] globallyUniqueString];
        self.name = dict[@"name"] ?: @"";
        self.issuer = dict[@"issuer"] ?: @"";
        self.secret = dict[@"secret"] ?: @"";
        
        NSString *typeStr = [dict[@"type"] lowercaseString];
        self.type = [typeStr isEqualToString:@"hotp"] ? AUAccountTypeHOTP : AUAccountTypeTOTP;
        
        NSString *algStr = [dict[@"algorithm"] uppercaseString];
        if ([algStr isEqualToString:@"SHA256"]) {
            self.algorithm = AUAlgorithmSHA256;
        } else if ([algStr isEqualToString:@"SHA512"]) {
            self.algorithm = AUAlgorithmSHA512;
        } else if ([algStr isEqualToString:@"MD5"]) {
            self.algorithm = AUAlgorithmMD5;
        } else {
            self.algorithm = AUAlgorithmSHA1;
        }
        
        NSNumber *dNum = dict[@"digits"];
        self.digits = (dNum && [dNum unsignedIntegerValue] == 8) ? 8 : 6;
        
        NSNumber *pNum = dict[@"period"];
        self.period = pNum ? [pNum unsignedIntegerValue] : 30;
        if (self.period == 0) self.period = 30;
        
        NSNumber *cNum = dict[@"counter"];
        self.counter = cNum ? [cNum unsignedLongLongValue] : 0;
        
        NSNumber *tNum = dict[@"created_at"];
        if (tNum) {
            self.createdAt = [NSDate dateWithTimeIntervalSince1970:[tNum doubleValue]];
        } else {
            self.createdAt = [NSDate date];
        }
        
        self.lastHOTPCode = dict[@"last_hotp_code"];
    }
    return self;
}

- (NSDictionary *)dictionaryRepresentation {
    NSMutableDictionary *dict = [NSMutableDictionary dictionary];
    if (self.uniqueId) dict[@"id"] = self.uniqueId;
    if (self.name) dict[@"name"] = self.name;
    if (self.issuer) dict[@"issuer"] = self.issuer;
    if (self.secret) dict[@"secret"] = self.secret;
    
    dict[@"type"] = (self.type == AUAccountTypeHOTP) ? @"hotp" : @"totp";
    
    NSString *algStr = @"SHA1";
    switch (self.algorithm) {
        case AUAlgorithmSHA256: algStr = @"SHA256"; break;
        case AUAlgorithmSHA512: algStr = @"SHA512"; break;
        case AUAlgorithmMD5: algStr = @"MD5"; break;
        default: algStr = @"SHA1"; break;
    }
    dict[@"algorithm"] = algStr;
    dict[@"digits"] = @(self.digits == 8 ? 8 : 6);
    dict[@"period"] = @(self.period > 0 ? self.period : 30);
    dict[@"counter"] = @(self.counter);
    if (self.createdAt) {
        dict[@"created_at"] = @([self.createdAt timeIntervalSince1970]);
    }
    if (self.lastHOTPCode) {
        dict[@"last_hotp_code"] = self.lastHOTPCode;
    }
    return dict;
}

- (NSData *)secretData {
    return [AUBase32 decodeString:self.secret];
}

- (NSString *)codeForTimestamp:(uint64_t)timestamp {
    if (self.type == AUAccountTypeHOTP) {
        if (self.lastHOTPCode.length > 0) {
            return self.lastHOTPCode;
        }
        return [self generateNextHOTPCode];
    }
    NSData *data = [self secretData];
    if (!data || data.length == 0) return @"------";
    return [AUOTPGenerator generateTOTPWithSecretData:data
                                            timestamp:timestamp
                                               period:self.period
                                            algorithm:self.algorithm
                                               digits:self.digits];
}

- (NSString *)currentCodeWithOffset:(NSInteger)timeOffset {
    int64_t now = (int64_t)[[NSDate date] timeIntervalSince1970] + timeOffset;
    if (now < 0) now = 0;
    return [self codeForTimestamp:(uint64_t)now];
}

- (NSString *)formattedCodeForTimestamp:(uint64_t)timestamp {
    return [AUOTPGenerator formatCode:[self codeForTimestamp:timestamp]];
}

- (NSString *)formattedCurrentCodeWithOffset:(NSInteger)timeOffset {
    return [AUOTPGenerator formatCode:[self currentCodeWithOffset:timeOffset]];
}

- (NSString *)generateNextHOTPCode {
    NSData *data = [self secretData];
    if (!data || data.length == 0) return @"------";
    NSString *code = [AUOTPGenerator generateCodeWithSecretData:data
                                                        counter:self.counter
                                                      algorithm:self.algorithm
                                                         digits:self.digits];
    self.lastHOTPCode = code;
    self.counter++;
    return code;
}

- (NSUInteger)remainingSecondsWithOffset:(NSInteger)timeOffset {
    if (self.type == AUAccountTypeHOTP) return 0;
    NSUInteger period = self.period > 0 ? self.period : 30;
    int64_t now = (int64_t)[[NSDate date] timeIntervalSince1970] + timeOffset;
    if (now < 0) now = 0;
    NSUInteger rem = period - (now % period);
    return rem;
}

- (CGFloat)progressFractionWithOffset:(NSInteger)timeOffset {
    if (self.type == AUAccountTypeHOTP) return 1.0f;
    NSUInteger period = self.period > 0 ? self.period : 30;
    NSUInteger rem = [self remainingSecondsWithOffset:timeOffset];
    return (CGFloat)rem / (CGFloat)period;
}

- (NSString *)displayName {
    if (self.issuer.length > 0) {
        return self.issuer;
    }
    if (self.name.length > 0) {
        return self.name;
    }
    return NSLocalizedString(@"Unnamed Account", @"Default account name");
}

- (NSString *)badgeMonogram {
    NSString *source = self.issuer.length > 0 ? self.issuer : self.name;
    if (source.length == 0) return @"2F";
    
    // Clean leading whitespace/symbols
    NSCharacterSet *letterSet = [NSCharacterSet letterCharacterSet];
    NSScanner *scanner = [NSScanner scannerWithString:source];
    NSString *letters = @"";
    if ([scanner scanCharactersFromSet:letterSet intoString:&letters] && letters.length > 0) {
        if (letters.length >= 2) {
            return [[letters substringToIndex:2] uppercaseString];
        }
        return [[letters substringToIndex:1] uppercaseString];
    }
    return [[source substringToIndex:1] uppercaseString];
}

- (UIColor *)badgeColor {
    NSString *low = [[self.issuer length] > 0 ? self.issuer : self.name lowercaseString];
    
    // Recognized brand palettes for classic iOS 6 look
    if ([low rangeOfString:@"google"].location != NSNotFound) {
        return [UIColor colorWithRed:0.26 green:0.52 blue:0.96 alpha:1.0]; // Google Blue
    }
    if ([low rangeOfString:@"github"].location != NSNotFound) {
        return [UIColor colorWithRed:0.20 green:0.20 blue:0.22 alpha:1.0]; // GitHub Dark
    }
    if ([low rangeOfString:@"microsoft"].location != NSNotFound || [low rangeOfString:@"azure"].location != NSNotFound) {
        return [UIColor colorWithRed:0.00 green:0.47 blue:0.84 alpha:1.0]; // MS Blue
    }
    if ([low rangeOfString:@"discord"].location != NSNotFound) {
        return [UIColor colorWithRed:0.35 green:0.40 blue:0.89 alpha:1.0]; // Discord Blurple
    }
    if ([low rangeOfString:@"amazon"].location != NSNotFound || [low rangeOfString:@"aws"].location != NSNotFound) {
        return [UIColor colorWithRed:0.93 green:0.55 blue:0.13 alpha:1.0]; // Amazon Orange
    }
    if ([low rangeOfString:@"dropbox"].location != NSNotFound) {
        return [UIColor colorWithRed:0.00 green:0.38 blue:0.89 alpha:1.0]; // Dropbox Blue
    }
    if ([low rangeOfString:@"twitter"].location != NSNotFound || [low rangeOfString:@"x.com"].location != NSNotFound) {
        return [UIColor colorWithRed:0.11 green:0.63 blue:0.95 alpha:1.0]; // Twitter Blue
    }
    if ([low rangeOfString:@"facebook"].location != NSNotFound || [low rangeOfString:@"meta"].location != NSNotFound) {
        return [UIColor colorWithRed:0.23 green:0.35 blue:0.60 alpha:1.0]; // FB Navy
    }
    if ([low rangeOfString:@"apple"].location != NSNotFound || [low rangeOfString:@"icloud"].location != NSNotFound) {
        return [UIColor colorWithRed:0.38 green:0.42 blue:0.46 alpha:1.0]; // Apple Slate
    }
    if ([low rangeOfString:@"reddit"].location != NSNotFound) {
        return [UIColor colorWithRed:1.00 green:0.27 blue:0.00 alpha:1.0]; // Reddit Orange
    }
    if ([low rangeOfString:@"steam"].location != NSNotFound) {
        return [UIColor colorWithRed:0.10 green:0.19 blue:0.29 alpha:1.0]; // Steam Steel
    }

    // Hash-based pleasant distinct tones
    NSUInteger hash = [low hash];
    static const uint32_t palette[] = {
        0x2C3E50, 0x16A085, 0x27AE60, 0x2980B9, 0x8E44AD,
        0xD35400, 0xC0392B, 0x7F8C8D, 0x1ABC9C, 0x34495E
    };
    uint32_t c = palette[hash % 10];
    CGFloat r = ((c >> 16) & 0xFF) / 255.0f;
    CGFloat g = ((c >> 8) & 0xFF) / 255.0f;
    CGFloat b = (c & 0xFF) / 255.0f;
    return [UIColor colorWithRed:r green:g blue:b alpha:1.0];
}

- (NSString *)otpauthURLString {
    NSString *typeStr = (self.type == AUAccountTypeHOTP) ? @"hotp" : @"totp";
    NSString *label = @"";
    if (self.issuer.length > 0 && self.name.length > 0) {
        label = [NSString stringWithFormat:@"%@:%@", self.issuer, self.name];
    } else if (self.issuer.length > 0) {
        label = self.issuer;
    } else if (self.name.length > 0) {
        label = self.name;
    } else {
        label = @"Account";
    }
    
    NSString *escapedLabel = [label stringByAddingPercentEscapesUsingEncoding:NSUTF8StringEncoding];
    NSMutableString *url = [NSMutableString stringWithFormat:@"otpauth://%@/%@?secret=%@", typeStr, escapedLabel, self.secret ?: @""];
    
    if (self.issuer.length > 0) {
        NSString *escIssuer = [self.issuer stringByAddingPercentEscapesUsingEncoding:NSUTF8StringEncoding];
        [url appendFormat:@"&issuer=%@", escIssuer];
    }
    
    if (self.algorithm != AUAlgorithmSHA1) {
        NSString *algStr = @"SHA1";
        if (self.algorithm == AUAlgorithmSHA256) algStr = @"SHA256";
        else if (self.algorithm == AUAlgorithmSHA512) algStr = @"SHA512";
        else if (self.algorithm == AUAlgorithmMD5) algStr = @"MD5";
        [url appendFormat:@"&algorithm=%@", algStr];
    }
    
    if (self.digits != 6) {
        [url appendFormat:@"&digits=%lu", (unsigned long)self.digits];
    }
    
    if (self.type == AUAccountTypeTOTP && self.period != 30 && self.period > 0) {
        [url appendFormat:@"&period=%lu", (unsigned long)self.period];
    }
    
    if (self.type == AUAccountTypeHOTP) {
        [url appendFormat:@"&counter=%llu", self.counter];
    }
    
    return url;
}

@end
