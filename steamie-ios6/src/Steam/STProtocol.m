#import "STProtocol.h"
#import "STSteam.h"

static NSDictionary *STLayouts(void)
{
    static NSDictionary *layouts;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSString *path = [[NSBundle mainBundle] pathForResource:@"SteamProtocol" ofType:@"json"];
        layouts = STNDict([ALUtils JSONObjectFromData:[NSData dataWithContentsOfFile:path]]);
    });
    return layouts;
}
static void STVarint(NSMutableData *data, uint64_t n)
{
    uint8_t bytes[10];
    int i = 0;
    do
    {
        bytes[i++] = (n & 127) | (n > 127 ? 128 : 0);
        n >>= 7;
    } while (n);
    [data appendBytes:bytes length:i];
}
static BOOL STReadVar(const uint8_t *b, NSUInteger end, NSUInteger *p, uint64_t *value)
{
    *value = 0;
    for (int shift = 0; shift < 70 && *p < end; shift += 7)
    {
        uint8_t n = b[(*p)++];
        if (shift == 63 && n > 1)
            return NO;
        *value |= (uint64_t)(n & 127) << shift;
        if (!(n & 128))
            return YES;
    }
    return NO;
}
static int STWire(NSString *type)
{
    if ([type isEqual:@"fixed64"] || [type isEqual:@"sfixed64"] || [type isEqual:@"double"])
        return 1;
    if ([type isEqual:@"fixed32"] || [type isEqual:@"sfixed32"] || [type isEqual:@"float"])
        return 5;
    if ([type isEqual:@"string"] || [type isEqual:@"bytes"] || STLayouts()[type])
        return 2;
    return 0;
}
NSData *STProtoEncode(NSString *name, NSDictionary *value)
{
    NSArray *layout = STLayouts()[name];
    if (!layout)
        return nil;
    NSMutableData *data = [NSMutableData data];
    for (NSArray *f in layout)
    {
        NSString *key = f[1], *type = f[2];
        id object = value[key];
        if (!object || object == [NSNull null])
            continue;
        NSArray *values = [f[3] boolValue] ? STNArr(object) : @[ object ];
        int wire = STWire(type);
        for (id v in values)
        {
            STVarint(data, ([f[0] unsignedIntValue] << 3) | wire);
            if (wire == 2)
            {
                NSData *part = STLayouts()[type]          ? STProtoEncode(type, STNDict(v))
                               : [type isEqual:@"string"] ? [STNStr(v) dataUsingEncoding:NSUTF8StringEncoding]
                                                          : v;
                if (![part isKindOfClass:[NSData class]])
                    return nil;
                STVarint(data, part.length);
                [data appendData:part];
            }
            else
            {
                uint64_t n = strtoull([[v description] UTF8String], NULL, 10);
                if ([type hasPrefix:@"sint"])
                {
                    int64_t s = [v longLongValue];
                    n = ((uint64_t)s << 1) ^ (uint64_t)(s >> 63);
                }
                if (!wire)
                    STVarint(data, n);
                else
                {
                    uint8_t b[8];
                    for (int i = 0; i < (wire == 1 ? 8 : 4); i++)
                        b[i] = (n >> (8 * i)) & 255;
                    [data appendBytes:b length:wire == 1 ? 8 : 4];
                }
            }
        }
    }
    return data;
}
static NSDictionary *STDecode(NSString *name, NSData *data, NSUInteger depth)
{
    if (depth > 20 || data.length > 8 * 1024 * 1024)
        return nil;
    NSArray *layout = STLayouts()[name];
    if (!layout)
        return nil;
    NSMutableDictionary *fields = [NSMutableDictionary dictionary],
                        *result = [NSMutableDictionary dictionary];
    for (NSArray *f in layout)
    {
        fields[f[0]] = f;
        if ([f[3] boolValue])
            result[f[1]] = [NSMutableArray array];
    }
    const uint8_t *b = data.bytes;
    NSUInteger p = 0, end = data.length;
    while (p < end)
    {
        uint64_t tag = 0, n = 0;
        if (!STReadVar(b, end, &p, &tag) || !(tag >> 3))
            return nil;
        int wire = tag & 7;
        NSArray *f = fields[@(tag >> 3)];
        NSString *type = f[2];
        id v = nil;
        if (wire == 2)
        {
            if (!STReadVar(b, end, &p, &n) || n > end - p)
                return nil;
            if (f)
            {
                NSData *part = [data subdataWithRange:NSMakeRange(p, (NSUInteger)n)];
                if (STLayouts()[type])
                    v = STDecode(type, part, depth + 1);
                else if ([type isEqual:@"string"])
                    v = [[NSString alloc] initWithData:part encoding:NSUTF8StringEncoding];
                else if ([type isEqual:@"bytes"])
                    v = part;
                else if ([f[3] boolValue] && STWire(type) == 0)
                {
                    NSUInteger q = p;
                    while (q < p + n)
                    {
                        uint64_t packed = 0;
                        if (!STReadVar(b, p + n, &q, &packed))
                            return nil;
                        [result[f[1]] addObject:[type hasSuffix:@"64"]
                                                    ? [NSString stringWithFormat:@"%llu", packed]
                                                    : @(packed)];
                    }
                }
            }
            p += (NSUInteger)n;
        }
        else if (wire == 0 || wire == 1 || wire == 5)
        {
            if (wire == 0)
            {
                if (!STReadVar(b, end, &p, &n))
                    return nil;
            }
            else
            {
                NSUInteger size = wire == 1 ? 8 : 4;
                if (end - p < size)
                    return nil;
                for (NSUInteger i = 0; i < size; i++)
                    n |= (uint64_t)b[p++] << (8 * i);
            }
            if (f)
            {
                if ([type hasPrefix:@"sint"])
                    n = (n >> 1) ^ -(n & 1);
                v = [type hasSuffix:@"64"] ? [NSString stringWithFormat:@"%llu", n] : @(n);
            }
        }
        else
            return nil;
        if (v && f)
        {
            if ([f[3] boolValue])
                [result[f[1]] addObject:v];
            else
                result[f[1]] = v;
        }
    }
    return result;
}
NSDictionary *STProtoDecode(NSString *name, NSData *data)
{
    return STDecode(name, data, 0);
}
