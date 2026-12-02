#import "AUGoogleMigration.h"
#import "AUBase32.h"

// Simple, reliable Base64 implementation for iOS 5/6 compatibility
static const char kBase64EncodingTable[] = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";

static NSString *AUBase64Encode(NSData *data) {
    if (!data || data.length == 0) return @"";
    const uint8_t *input = (const uint8_t *)[data bytes];
    size_t length = [data length];
    
    NSMutableString *result = [NSMutableString stringWithCapacity:((length + 2) / 3) * 4];
    for (size_t i = 0; i < length; i += 3) {
        uint32_t val = (input[i] << 16);
        if (i + 1 < length) val |= (input[i + 1] << 8);
        if (i + 2 < length) val |= input[i + 2];
        
        [result appendFormat:@"%c%c%c%c",
            kBase64EncodingTable[(val >> 18) & 0x3F],
            kBase64EncodingTable[(val >> 12) & 0x3F],
            (i + 1 < length) ? kBase64EncodingTable[(val >> 6) & 0x3F] : '=',
            (i + 2 < length) ? kBase64EncodingTable[val & 0x3F] : '='];
    }
    return result;
}

static NSData *AUBase64Decode(NSString *string) {
    if (!string || string.length == 0) return nil;
    
    // Clean string of whitespace and newlines
    NSString *clean = [[string componentsSeparatedByCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] componentsJoinedByString:@""];
    const char *src = [clean UTF8String];
    size_t len = strlen(src);
    if (len == 0) return nil;
    
    static int8_t decodingTable[256];
    static BOOL tableInitialized = NO;
    if (!tableInitialized) {
        memset(decodingTable, -1, sizeof(decodingTable));
        for (int i = 0; i < 64; i++) {
            decodingTable[(uint8_t)kBase64EncodingTable[i]] = (int8_t)i;
        }
        tableInitialized = YES;
    }
    
    NSMutableData *result = [NSMutableData dataWithCapacity:(len * 3) / 4];
    uint32_t buffer = 0;
    int bitsCollected = 0;
    
    for (size_t i = 0; i < len; i++) {
        char c = src[i];
        if (c == '=') break;
        int8_t val = decodingTable[(uint8_t)c];
        if (val < 0) continue;
        
        buffer = (buffer << 6) | (val & 0x3F);
        bitsCollected += 6;
        
        if (bitsCollected >= 8) {
            uint8_t byte = (uint8_t)((buffer >> (bitsCollected - 8)) & 0xFF);
            [result appendBytes:&byte length:1];
            bitsCollected -= 8;
        }
    }
    
    return result;
}

// Protobuf Varint Helpers
static BOOL ReadVarint(const uint8_t *bytes, size_t len, size_t *offset, uint64_t *outVal) {
    uint64_t val = 0;
    int shift = 0;
    while (*offset < len) {
        uint8_t b = bytes[(*offset)++];
        val |= ((uint64_t)(b & 0x7F)) << shift;
        if ((b & 0x80) == 0) {
            *outVal = val;
            return YES;
        }
        shift += 7;
        if (shift >= 64) return NO;
    }
    return NO;
}

static void WriteVarint(NSMutableData *data, uint64_t val) {
    while (val >= 0x80) {
        uint8_t b = (uint8_t)((val & 0x7F) | 0x80);
        [data appendBytes:&b length:1];
        val >>= 7;
    }
    uint8_t b = (uint8_t)(val & 0x7F);
    [data appendBytes:&b length:1];
}

static void SkipField(uint8_t wireType, const uint8_t *bytes, size_t len, size_t *offset) {
    switch (wireType) {
        case 0: { // Varint
            uint64_t dummy;
            ReadVarint(bytes, len, offset, &dummy);
            break;
        }
        case 1: // 64-bit
            *offset += 8;
            break;
        case 2: { // Length-delimited
            uint64_t l;
            if (ReadVarint(bytes, len, offset, &l)) {
                *offset += (size_t)l;
            }
            break;
        }
        case 5: // 32-bit
            *offset += 4;
            break;
        default:
            break;
    }
}

@implementation AUGoogleMigration

+ (BOOL)isMigrationURLString:(NSString *)urlString {
    if (!urlString) return NO;
    return [urlString hasPrefix:@"otpauth-migration://offline"] || [urlString hasPrefix:@"otpauth-migration:"];
}

+ (NSArray<AUAccount *> *)accountsFromMigrationURLString:(NSString *)urlString error:(NSError **)error {
    if (!urlString || urlString.length == 0) {
        if (error) *error = [NSError errorWithDomain:@"AUGoogleMigration" code:1 userInfo:@{NSLocalizedDescriptionKey: @"Empty URL"}];
        return nil;
    }
    
    // Extract 'data' parameter from query string
    NSRange range = [urlString rangeOfString:@"data="];
    if (range.location == NSNotFound) {
        if (error) *error = [NSError errorWithDomain:@"AUGoogleMigration" code:2 userInfo:@{NSLocalizedDescriptionKey: @"Missing data parameter"}];
        return nil;
    }
    
    NSString *dataParam = [urlString substringFromIndex:range.location + range.length];
    NSRange ampRange = [dataParam rangeOfString:@"&"];
    if (ampRange.location != NSNotFound) {
        dataParam = [dataParam substringToIndex:ampRange.location];
    }
    
    // Percent unescape
    dataParam = [dataParam stringByReplacingPercentEscapesUsingEncoding:NSUTF8StringEncoding];
    
    NSData *payloadData = AUBase64Decode(dataParam);
    if (!payloadData || payloadData.length == 0) {
        if (error) *error = [NSError errorWithDomain:@"AUGoogleMigration" code:3 userInfo:@{NSLocalizedDescriptionKey: @"Failed to decode base64 data"}];
        return nil;
    }
    
    return [self accountsFromPayloadData:payloadData error:error];
}

+ (NSArray<AUAccount *> *)accountsFromPayloadData:(NSData *)payloadData error:(NSError **)error {
    if (!payloadData || payloadData.length == 0) return @[];
    
    const uint8_t *bytes = (const uint8_t *)[payloadData bytes];
    size_t totalLen = [payloadData length];
    size_t offset = 0;
    
    NSMutableArray *accounts = [NSMutableArray array];
    
    // Parse MigrationPayload protobuf
    while (offset < totalLen) {
        uint64_t key;
        if (!ReadVarint(bytes, totalLen, &offset, &key)) break;
        uint32_t fieldNum = (uint32_t)(key >> 3);
        uint8_t wireType = (uint8_t)(key & 0x07);
        
        if (fieldNum == 1 && wireType == 2) {
            // repeated OtpParameters otp_parameters = 1
            uint64_t paramLen;
            if (!ReadVarint(bytes, totalLen, &offset, &paramLen)) break;
            size_t subEnd = offset + (size_t)paramLen;
            if (subEnd > totalLen) subEnd = totalLen;
            
            NSData *secretBytes = nil;
            NSString *name = @"";
            NSString *issuer = @"";
            AUAlgorithm alg = AUAlgorithmSHA1;
            NSUInteger digits = 6;
            AUAccountType type = AUAccountTypeTOTP;
            uint64_t counter = 0;
            
            // Parse OtpParameters submessage
            while (offset < subEnd) {
                uint64_t subKey;
                if (!ReadVarint(bytes, subEnd, &offset, &subKey)) break;
                uint32_t subField = (uint32_t)(subKey >> 3);
                uint8_t subWire = (uint8_t)(subKey & 0x07);
                
                if (subField == 1 && subWire == 2) { // bytes secret = 1
                    uint64_t slen;
                    if (ReadVarint(bytes, subEnd, &offset, &slen)) {
                        if (offset + slen <= subEnd) {
                            secretBytes = [NSData dataWithBytes:bytes + offset length:(size_t)slen];
                            offset += (size_t)slen;
                        }
                    }
                } else if (subField == 2 && subWire == 2) { // string name = 2
                    uint64_t nlen;
                    if (ReadVarint(bytes, subEnd, &offset, &nlen)) {
                        if (offset + nlen <= subEnd) {
                            name = [[NSString alloc] initWithBytes:bytes + offset length:(size_t)nlen encoding:NSUTF8StringEncoding] ?: @"";
                            offset += (size_t)nlen;
                        }
                    }
                } else if (subField == 3 && subWire == 2) { // string issuer = 3
                    uint64_t ilen;
                    if (ReadVarint(bytes, subEnd, &offset, &ilen)) {
                        if (offset + ilen <= subEnd) {
                            issuer = [[NSString alloc] initWithBytes:bytes + offset length:(size_t)ilen encoding:NSUTF8StringEncoding] ?: @"";
                            offset += (size_t)ilen;
                        }
                    }
                } else if (subField == 4 && subWire == 0) { // Algorithm algorithm = 4
                    uint64_t aval;
                    if (ReadVarint(bytes, subEnd, &offset, &aval)) {
                        if (aval == 2) alg = AUAlgorithmSHA256;
                        else if (aval == 3) alg = AUAlgorithmSHA512;
                        else if (aval == 4) alg = AUAlgorithmMD5;
                        else alg = AUAlgorithmSHA1;
                    }
                } else if (subField == 5 && subWire == 0) { // DigitCount digits = 5
                    uint64_t dval;
                    if (ReadVarint(bytes, subEnd, &offset, &dval)) {
                        digits = (dval == 2) ? 8 : 6;
                    }
                } else if (subField == 6 && subWire == 0) { // OtpType type = 6
                    uint64_t tval;
                    if (ReadVarint(bytes, subEnd, &offset, &tval)) {
                        type = (tval == 1) ? AUAccountTypeHOTP : AUAccountTypeTOTP;
                    }
                } else if (subField == 7 && subWire == 0) { // int64 counter = 7
                    ReadVarint(bytes, subEnd, &offset, &counter);
                } else {
                    SkipField(subWire, bytes, subEnd, &offset);
                }
            }
            
            // If secret is present, create account
            if (secretBytes && secretBytes.length > 0) {
                NSString *b32Secret = [AUBase32 encodeData:secretBytes];
                
                // If issuer is empty, check if name has "Issuer:account" format
                if (issuer.length == 0 && [name rangeOfString:@":"].location != NSNotFound) {
                    NSArray *parts = [name componentsSeparatedByString:@":"];
                    if (parts.count >= 2) {
                        issuer = [parts[0] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
                        name = [parts[1] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
                    }
                }
                
                AUAccount *acc = [AUAccount accountWithSecret:b32Secret name:name issuer:issuer];
                acc.algorithm = alg;
                acc.digits = digits;
                acc.type = type;
                acc.counter = counter;
                [accounts addObject:acc];
            }
            
            offset = subEnd;
        } else {
            SkipField(wireType, bytes, totalLen, &offset);
        }
    }
    
    return accounts;
}

+ (NSData *)payloadDataFromAccounts:(NSArray<AUAccount *> *)accounts {
    NSMutableData *payload = [NSMutableData data];
    
    for (AUAccount *acc in accounts) {
        NSMutableData *submsg = [NSMutableData data];
        
        // Field 1: bytes secret = 1 (Tag = (1 << 3) | 2 = 0x0A)
        NSData *sdata = [acc secretData];
        if (sdata && sdata.length > 0) {
            WriteVarint(submsg, (1 << 3) | 2);
            WriteVarint(submsg, sdata.length);
            [submsg appendData:sdata];
        }
        
        // Field 2: string name = 2 (Tag = (2 << 3) | 2 = 0x12)
        NSString *nameStr = acc.name ?: @"";
        if (acc.issuer.length > 0 && ![nameStr hasPrefix:acc.issuer]) {
            nameStr = [NSString stringWithFormat:@"%@:%@", acc.issuer, nameStr];
        }
        NSData *ndata = [nameStr dataUsingEncoding:NSUTF8StringEncoding];
        if (ndata && ndata.length > 0) {
            WriteVarint(submsg, (2 << 3) | 2);
            WriteVarint(submsg, ndata.length);
            [submsg appendData:ndata];
        }
        
        // Field 3: string issuer = 3 (Tag = (3 << 3) | 2 = 0x1A)
        NSData *idata = [acc.issuer dataUsingEncoding:NSUTF8StringEncoding];
        if (idata && idata.length > 0) {
            WriteVarint(submsg, (3 << 3) | 2);
            WriteVarint(submsg, idata.length);
            [submsg appendData:idata];
        }
        
        // Field 4: Algorithm algorithm = 4 (Tag = (4 << 3) | 0 = 0x20)
        uint64_t aval = 1; // SHA1
        if (acc.algorithm == AUAlgorithmSHA256) aval = 2;
        else if (acc.algorithm == AUAlgorithmSHA512) aval = 3;
        else if (acc.algorithm == AUAlgorithmMD5) aval = 4;
        WriteVarint(submsg, (4 << 3) | 0);
        WriteVarint(submsg, aval);
        
        // Field 5: DigitCount digits = 5 (Tag = (5 << 3) | 0 = 0x28)
        uint64_t dval = (acc.digits == 8) ? 2 : 1;
        WriteVarint(submsg, (5 << 3) | 0);
        WriteVarint(submsg, dval);
        
        // Field 6: OtpType type = 6 (Tag = (6 << 3) | 0 = 0x30)
        uint64_t tval = (acc.type == AUAccountTypeHOTP) ? 1 : 2;
        WriteVarint(submsg, (6 << 3) | 0);
        WriteVarint(submsg, tval);
        
        // Field 7: int64 counter = 7 (Tag = (7 << 3) | 0 = 0x38)
        if (acc.type == AUAccountTypeHOTP) {
            WriteVarint(submsg, (7 << 3) | 0);
            WriteVarint(submsg, acc.counter);
        }
        
        // Append OtpParameters to MigrationPayload (Tag = (1 << 3) | 2 = 0x0A)
        WriteVarint(payload, (1 << 3) | 2);
        WriteVarint(payload, submsg.length);
        [payload appendData:submsg];
    }
    
    // Field 2: int32 version = 2 (Tag = (2 << 3) | 0 = 0x10)
    WriteVarint(payload, (2 << 3) | 0);
    WriteVarint(payload, 1);
    
    // Field 3: int32 batch_size = 3 (Tag = (3 << 3) | 0 = 0x18)
    WriteVarint(payload, (3 << 3) | 0);
    WriteVarint(payload, 1);
    
    // Field 4: int32 batch_index = 4 (Tag = (4 << 3) | 0 = 0x20)
    WriteVarint(payload, (4 << 3) | 0);
    WriteVarint(payload, 0);
    
    // Field 5: int32 batch_id = 5 (Tag = (5 << 3) | 0 = 0x28)
    WriteVarint(payload, (5 << 3) | 0);
    WriteVarint(payload, arc4random());
    
    return payload;
}

+ (NSString *)migrationURLStringFromAccounts:(NSArray<AUAccount *> *)accounts {
    NSData *data = [self payloadDataFromAccounts:accounts];
    NSString *b64 = AUBase64Encode(data);
    NSString *escaped = [b64 stringByAddingPercentEscapesUsingEncoding:NSUTF8StringEncoding];
    return [NSString stringWithFormat:@"otpauth-migration://offline?data=%@", escaped];
}

@end
