#import "TRBencode.h"
#import "TRCommon.h"

@interface TRBencodeDecoder : NSObject
@property (nonatomic, strong) NSData *data;
@property (nonatomic, assign) const unsigned char *bytes;
@property (nonatomic, assign) NSUInteger length;
@property (nonatomic, assign) NSUInteger offset;
@end

@implementation TRBencodeDecoder

- (instancetype)initWithData:(NSData *)data
{
    self = [super init];
    if (self) {
        _data = data;
        _bytes = (const unsigned char *)data.bytes;
        _length = data.length;
        _offset = 0;
    }
    return self;
}

- (id)decodeNextWithError:(NSError **)error
{
    if (_offset >= _length) {
        if (error) *error = TRMakeError(TRErrorBencode, @"Unexpected end of bencoded data");
        return nil;
    }

    unsigned char c = _bytes[_offset];
    if (c == 'i') {
        // Integer: i<digits>e
        _offset++;
        NSUInteger start = _offset;
        while (_offset < _length && _bytes[_offset] != 'e') {
            _offset++;
        }
        if (_offset >= _length) {
            if (error) *error = TRMakeError(TRErrorBencode, @"Unterminated integer");
            return nil;
        }
        NSUInteger len = _offset - start;
        _offset++; // skip 'e'
        NSString *numStr = [[NSString alloc] initWithBytes:_bytes + start length:len encoding:NSASCIIStringEncoding];
        long long val = [numStr longLongValue];
        return [NSNumber numberWithLongLong:val];
    } else if (c >= '0' && c <= '9') {
        // Byte string: <length>:<bytes>
        NSUInteger start = _offset;
        while (_offset < _length && _bytes[_offset] != ':') {
            _offset++;
        }
        if (_offset >= _length) {
            if (error) *error = TRMakeError(TRErrorBencode, @"Invalid string length prefix");
            return nil;
        }
        NSUInteger numLen = _offset - start;
        NSString *lenStr = [[NSString alloc] initWithBytes:_bytes + start length:numLen encoding:NSASCIIStringEncoding];
        long long strLen = [lenStr longLongValue];
        _offset++; // skip ':'
        if (strLen < 0 || _offset + (NSUInteger)strLen > _length) {
            if (error) *error = TRMakeError(TRErrorBencode, @"String length out of bounds");
            return nil;
        }
        NSData *strData = [NSData dataWithBytes:_bytes + _offset length:(NSUInteger)strLen];
        _offset += (NSUInteger)strLen;

        // Try decoding as UTF-8 string; if valid and contains no nulls, return NSString; else return NSData
        NSString *utf8 = [[NSString alloc] initWithData:strData encoding:NSUTF8StringEncoding];
        if (utf8) {
            return utf8;
        }
        return strData;
    } else if (c == 'l') {
        // List: l<items>e
        _offset++;
        NSMutableArray *list = [NSMutableArray array];
        while (_offset < _length && _bytes[_offset] != 'e') {
            id item = [self decodeNextWithError:error];
            if (!item) return nil;
            [list addObject:item];
        }
        if (_offset >= _length) {
            if (error) *error = TRMakeError(TRErrorBencode, @"Unterminated list");
            return nil;
        }
        _offset++; // skip 'e'
        return [list copy];
    } else if (c == 'd') {
        // Dictionary: d<key><value>...e
        _offset++;
        NSMutableDictionary *dict = [NSMutableDictionary dictionary];
        while (_offset < _length && _bytes[_offset] != 'e') {
            id keyObj = [self decodeNextWithError:error];
            if (!keyObj) return nil;
            NSString *key = nil;
            if ([keyObj isKindOfClass:[NSString class]]) {
                key = (NSString *)keyObj;
            } else if ([keyObj isKindOfClass:[NSData class]]) {
                key = [[NSString alloc] initWithData:(NSData *)keyObj encoding:NSISOLatin1StringEncoding];
            } else {
                if (error) *error = TRMakeError(TRErrorBencode, @"Dictionary key must be a string");
                return nil;
            }
            id val = [self decodeNextWithError:error];
            if (!val) return nil;
            dict[key] = val;
        }
        if (_offset >= _length) {
            if (error) *error = TRMakeError(TRErrorBencode, @"Unterminated dictionary");
            return nil;
        }
        _offset++; // skip 'e'
        return [dict copy];
    } else {
        if (error) *error = TRMakeError(TRErrorBencode, [NSString stringWithFormat:@"Invalid bencode marker: %c (%d)", c, c]);
        return nil;
    }
}

@end

@implementation TRBencode

+ (id)decodeData:(NSData *)data consumedBytes:(NSUInteger *)outConsumed error:(NSError **)error
{
    if (!data.length) {
        if (error) *error = TRMakeError(TRErrorBencode, @"Empty data");
        return nil;
    }
    TRBencodeDecoder *decoder = [[TRBencodeDecoder alloc] initWithData:data];
    id res = [decoder decodeNextWithError:error];
    if (outConsumed) {
        *outConsumed = decoder.offset;
    }
    return res;
}

+ (id)decodeData:(NSData *)data error:(NSError **)error
{
    return [self decodeData:data consumedBytes:NULL error:error];
}

+ (NSData *)extractRawDictionaryValueForKey:(NSString *)targetKey fromData:(NSData *)data
{
    if (!data.length || !targetKey.length) return nil;
    const unsigned char *bytes = (const unsigned char *)data.bytes;
    NSUInteger len = data.length;
    if (bytes[0] != 'd') return nil;

    TRBencodeDecoder *decoder = [[TRBencodeDecoder alloc] initWithData:data];
    decoder.offset = 1; // skip leading 'd'

    while (decoder.offset < len && bytes[decoder.offset] != 'e') {
        id keyObj = [decoder decodeNextWithError:nil];
        if (!keyObj) return nil;
        NSString *key = [keyObj isKindOfClass:[NSString class]] ? keyObj : nil;
        if (!key && [keyObj isKindOfClass:[NSData class]]) {
            key = [[NSString alloc] initWithData:keyObj encoding:NSUTF8StringEncoding];
        }

        NSUInteger valueStart = decoder.offset;
        // Decode value to advance pointer
        id val = [decoder decodeNextWithError:nil];
        if (!val) return nil;
        NSUInteger valueEnd = decoder.offset;

        if ([key isEqualToString:targetKey]) {
            return [data subdataWithRange:NSMakeRange(valueStart, valueEnd - valueStart)];
        }
    }
    return nil;
}

+ (NSData *)encodeObject:(id)object error:(NSError **)error
{
    NSMutableData *result = [NSMutableData data];
    if ([object isKindOfClass:[NSNumber class]]) {
        NSNumber *num = (NSNumber *)object;
        NSString *str = [NSString stringWithFormat:@"i%llde", [num longLongValue]];
        [result appendData:[str dataUsingEncoding:NSASCIIStringEncoding]];
    } else if ([object isKindOfClass:[NSString class]]) {
        NSData *utf8 = [(NSString *)object dataUsingEncoding:NSUTF8StringEncoding];
        NSString *prefix = [NSString stringWithFormat:@"%lu:", (unsigned long)utf8.length];
        [result appendData:[prefix dataUsingEncoding:NSASCIIStringEncoding]];
        [result appendData:utf8];
    } else if ([object isKindOfClass:[NSData class]]) {
        NSData *data = (NSData *)object;
        NSString *prefix = [NSString stringWithFormat:@"%lu:", (unsigned long)data.length];
        [result appendData:[prefix dataUsingEncoding:NSASCIIStringEncoding]];
        [result appendData:data];
    } else if ([object isKindOfClass:[NSArray class]]) {
        [result appendBytes:"l" length:1];
        for (id item in (NSArray *)object) {
            NSData *itemData = [self encodeObject:item error:error];
            if (!itemData) return nil;
            [result appendData:itemData];
        }
        [result appendBytes:"e" length:1];
    } else if ([object isKindOfClass:[NSDictionary class]]) {
        [result appendBytes:"d" length:1];
        NSDictionary *dict = (NSDictionary *)object;
        NSArray *sortedKeys = [[dict allKeys] sortedArrayUsingSelector:@selector(compare:)];
        for (id key in sortedKeys) {
            NSString *keyStr = [key description];
            NSData *keyEncoded = [self encodeObject:keyStr error:error];
            if (!keyEncoded) return nil;
            [result appendData:keyEncoded];
            NSData *valEncoded = [self encodeObject:dict[key] error:error];
            if (!valEncoded) return nil;
            [result appendData:valEncoded];
        }
        [result appendBytes:"e" length:1];
    } else {
        if (error) *error = TRMakeError(TRErrorBencode, [NSString stringWithFormat:@"Unsupported object type for bencode: %@", [object class]]);
        return nil;
    }
    return [result copy];
}

@end
