#import "AUURIParser.h"
#import "AUGoogleMigration.h"
#import "AUBase32.h"

@implementation AUURIParser

+ (AUAccount *)accountFromOTPAuthURL:(NSURL *)url {
    if (!url) return nil;
    return [self accountFromOTPAuthURLString:[url absoluteString]];
}

+ (AUAccount *)accountFromOTPAuthURLString:(NSString *)urlString {
    if (!urlString || urlString.length == 0) return nil;
    
    // Check if it's an otpauth:// scheme
    if (![urlString hasPrefix:@"otpauth://"]) {
        return nil;
    }
    
    // Example: otpauth://totp/GitHub:sam?secret=JBSWY3DPEHPK3PXP&issuer=GitHub&algorithm=SHA1&digits=6&period=30
    NSString *withoutScheme = [urlString substringFromIndex:@"otpauth://".length];
    NSRange slashRange = [withoutScheme rangeOfString:@"/"];
    if (slashRange.location == NSNotFound) return nil;
    
    NSString *typeStr = [[withoutScheme substringToIndex:slashRange.location] lowercaseString];
    AUAccountType type = [typeStr isEqualToString:@"hotp"] ? AUAccountTypeHOTP : AUAccountTypeTOTP;
    
    NSString *rest = [withoutScheme substringFromIndex:slashRange.location + 1];
    NSString *labelPart = rest;
    NSString *queryPart = @"";
    
    NSRange questionRange = [rest rangeOfString:@"?"];
    if (questionRange.location != NSNotFound) {
        labelPart = [rest substringToIndex:questionRange.location];
        queryPart = [rest substringFromIndex:questionRange.location + 1];
    }
    
    labelPart = [labelPart stringByReplacingPercentEscapesUsingEncoding:NSUTF8StringEncoding] ?: labelPart;
    
    NSString *issuer = @"";
    NSString *name = labelPart;
    NSRange colonRange = [labelPart rangeOfString:@":"];
    if (colonRange.location != NSNotFound) {
        issuer = [labelPart substringToIndex:colonRange.location];
        name = [labelPart substringFromIndex:colonRange.location + 1];
    }
    
    // Parse query parameters
    NSMutableDictionary *queryParams = [NSMutableDictionary dictionary];
    NSArray *pairs = [queryPart componentsSeparatedByString:@"&"];
    for (NSString *pair in pairs) {
        NSArray *kv = [pair componentsSeparatedByString:@"="];
        if (kv.count == 2) {
            NSString *k = [[kv[0] lowercaseString] stringByReplacingPercentEscapesUsingEncoding:NSUTF8StringEncoding];
            NSString *v = [kv[1] stringByReplacingPercentEscapesUsingEncoding:NSUTF8StringEncoding];
            queryParams[k] = v;
        }
    }
    
    NSString *secret = queryParams[@"secret"];
    if (!secret || secret.length == 0) return nil;
    
    if (queryParams[@"issuer"]) {
        issuer = queryParams[@"issuer"];
    }
    
    AUAlgorithm alg = AUAlgorithmSHA1;
    NSString *algStr = [queryParams[@"algorithm"] uppercaseString];
    if ([algStr isEqualToString:@"SHA256"]) alg = AUAlgorithmSHA256;
    else if ([algStr isEqualToString:@"SHA512"]) alg = AUAlgorithmSHA512;
    else if ([algStr isEqualToString:@"MD5"]) alg = AUAlgorithmMD5;
    
    NSUInteger digits = 6;
    if (queryParams[@"digits"]) {
        digits = (NSUInteger)[queryParams[@"digits"] integerValue];
        if (digits != 8) digits = 6;
    }
    
    NSUInteger period = 30;
    if (queryParams[@"period"]) {
        period = (NSUInteger)[queryParams[@"period"] integerValue];
        if (period == 0) period = 30;
    }
    
    uint64_t counter = 0;
    if (queryParams[@"counter"]) {
        counter = (uint64_t)[queryParams[@"counter"] longLongValue];
    }
    
    AUAccount *acc = [AUAccount accountWithSecret:secret name:name issuer:issuer];
    acc.type = type;
    acc.algorithm = alg;
    acc.digits = digits;
    acc.period = period;
    acc.counter = counter;
    return acc;
}

+ (NSArray<AUAccount *> *)parseAccountsFromText:(NSString *)text error:(NSError **)error {
    if (!text || text.length == 0) {
        if (error) *error = [NSError errorWithDomain:@"AUURIParser" code:1 userInfo:@{NSLocalizedDescriptionKey: @"Empty text input"}];
        return @[];
    }
    
    NSString *trimmed = [text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    
    // 1. Google Authenticator migration payload
    if ([AUGoogleMigration isMigrationURLString:trimmed]) {
        return [AUGoogleMigration accountsFromMigrationURLString:trimmed error:error];
    }
    
    // 2. JSON Backup format
    if ([trimmed hasPrefix:@"{"] || [trimmed hasPrefix:@"["]) {
        NSData *jsonData = [trimmed dataUsingEncoding:NSUTF8StringEncoding];
        if (jsonData) {
            id parsed = [NSJSONSerialization JSONObjectWithData:jsonData options:0 error:nil];
            NSArray *accountsList = nil;
            if ([parsed isKindOfClass:[NSDictionary class]]) {
                accountsList = parsed[@"accounts"];
            } else if ([parsed isKindOfClass:[NSArray class]]) {
                accountsList = parsed;
            }
            if (accountsList && [accountsList isKindOfClass:[NSArray class]]) {
                NSMutableArray *results = [NSMutableArray array];
                for (id item in accountsList) {
                    if ([item isKindOfClass:[NSDictionary class]]) {
                        AUAccount *acc = [[AUAccount alloc] initWithDictionary:item];
                        if (acc.secret.length > 0) {
                            [results addObject:acc];
                        }
                    }
                }
                if (results.count > 0) return results;
            }
        }
    }
    
    // 3. Multi-line or Single line otpauth:// URIs
    NSMutableArray *results = [NSMutableArray array];
    NSArray *lines = [trimmed componentsSeparatedByCharactersInSet:[NSCharacterSet newlineCharacterSet]];
    for (NSString *rawLine in lines) {
        NSString *line = [rawLine stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
        if (line.length == 0) continue;
        
        if ([AUGoogleMigration isMigrationURLString:line]) {
            NSArray *migrated = [AUGoogleMigration accountsFromMigrationURLString:line error:nil];
            if (migrated) [results addObjectsFromArray:migrated];
            continue;
        }
        
        if ([line hasPrefix:@"otpauth://"]) {
            AUAccount *acc = [self accountFromOTPAuthURLString:line];
            if (acc) [results addObject:acc];
            continue;
        }
    }
    if (results.count > 0) return results;
    
    // 4. Raw Base32 key fallback
    NSData *decoded = [AUBase32 decodeString:trimmed];
    if (decoded && decoded.length >= 5) {
        AUAccount *single = [AUAccount accountWithSecret:trimmed
                                                    name:NSLocalizedString(@"Imported Key", @"Default imported label")
                                                  issuer:@""];
        return @[single];
    }
    
    if (error) {
        *error = [NSError errorWithDomain:@"AUURIParser" code:2 userInfo:@{NSLocalizedDescriptionKey: @"Unrecognized format"}];
    }
    return @[];
}

@end
