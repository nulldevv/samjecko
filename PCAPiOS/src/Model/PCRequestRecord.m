#import "PCRequestRecord.h"
#import "PCCommon.h"
#include <zlib.h>

static NSData *PCGunzipIfNeeded(NSData *data)
{
    if (!data || data.length < 18) return data;
    const uint8_t *bytes = (const uint8_t *)data.bytes;
    if (bytes[0] != 0x1f || bytes[1] != 0x8b) return data;

    z_stream strm;
    memset(&strm, 0, sizeof(strm));
    strm.next_in = (Bytef *)data.bytes;
    strm.avail_in = (uInt)data.length;
    if (inflateInit2(&strm, 15 + 32) != Z_OK) return data;

    NSMutableData *out = [NSMutableData dataWithCapacity:data.length * 3];
    uint8_t buf[8192];
    int ret = Z_OK;
    while (ret == Z_OK && out.length < 512 * 1024) {
        strm.next_out = buf;
        strm.avail_out = sizeof(buf);
        ret = inflate(&strm, Z_SYNC_FLUSH);
        size_t have = sizeof(buf) - strm.avail_out;
        if (have > 0) [out appendBytes:buf length:have];
    }
    inflateEnd(&strm);
    return (out.length > 0) ? out : data;
}

@implementation PCArgumentItem
+ (instancetype)itemWithName:(NSString *)name value:(NSString *)value source:(NSString *)source
{
    PCArgumentItem *item = [[PCArgumentItem alloc] init];
    item.name = name ?: @"";
    item.value = value ?: @"";
    item.source = source ?: @"";
    return item;
}
@end

static NSString *PCPercentDecode(NSString *input)
{
    if (!input.length) return @"";
    NSString *plusReplaced = [input stringByReplacingOccurrencesOfString:@"+" withString:@" "];
    NSString *decoded = [plusReplaced stringByReplacingPercentEscapesUsingEncoding:NSUTF8StringEncoding];
    if (!decoded) {
        decoded = [plusReplaced stringByReplacingPercentEscapesUsingEncoding:NSISOLatin1StringEncoding];
    }
    return decoded ?: plusReplaced;
}

static void PCFlattenJSON(id obj, NSString *prefix, NSMutableArray *outItems)
{
    if (!obj || [obj isKindOfClass:[NSNull class]]) {
        if (prefix.length) [outItems addObject:[PCArgumentItem itemWithName:prefix value:@"null" source:@"JSON"]];
        return;
    }
    if ([obj isKindOfClass:[NSDictionary class]]) {
        NSDictionary *dict = (NSDictionary *)obj;
        NSArray *keys = [[dict allKeys] sortedArrayUsingSelector:@selector(compare:)];
        for (id k in keys) {
            NSString *keyStr = [k description];
            NSString *nextPrefix = prefix.length ? [NSString stringWithFormat:@"%@.%@", prefix, keyStr] : keyStr;
            PCFlattenJSON(dict[k], nextPrefix, outItems);
        }
        return;
    }
    if ([obj isKindOfClass:[NSArray class]]) {
        NSArray *arr = (NSArray *)obj;
        for (NSUInteger i = 0; i < arr.count; i++) {
            NSString *nextPrefix = [NSString stringWithFormat:@"%@[%lu]", prefix ?: @"root", (unsigned long)i];
            PCFlattenJSON(arr[i], nextPrefix, outItems);
        }
        return;
    }
    NSString *val = [obj description] ?: @"";
    [outItems addObject:[PCArgumentItem itemWithName:(prefix.length ? prefix : @"value") value:val source:@"JSON"]];
}

@implementation PCRequestRecord

- (instancetype)init
{
    self = [super init];
    if (self) {
        CFUUIDRef uuid = CFUUIDCreate(kCFAllocatorDefault);
        CFStringRef uuidStr = CFUUIDCreateString(kCFAllocatorDefault, uuid);
        _recordId = [(__bridge NSString *)uuidStr copy];
        if (uuidStr) CFRelease(uuidStr);
        if (uuid) CFRelease(uuid);
        _timestamp = [[NSDate date] timeIntervalSince1970];
        _method = @"GET";
        _captureSource = @"Substrate Hook";
    }
    return self;
}

- (void)populateURLComponents
{
    if (!self.url.length) return;
    NSURL *u = [NSURL URLWithString:self.url];
    if (!u) return;
    if (!self.scheme.length) self.scheme = [u.scheme lowercaseString] ?: @"http";
    if (!self.host.length) self.host = u.host ?: @"";
    if (self.port <= 0) {
        if (u.port) self.port = [u.port integerValue];
        else self.port = ([self.scheme isEqualToString:@"https"] ? 443 : 80);
    }
    if (!self.path.length) {
        NSString *p = u.path;
        self.path = p.length ? p : @"/";
    }
    if (!self.queryString.length && u.query.length) {
        self.queryString = u.query;
    }
}

+ (NSArray *)parseURLEncodedString:(NSString *)str source:(NSString *)source
{
    NSMutableArray *items = [NSMutableArray array];
    if (!str.length) return items;
    NSArray *pairs = [str componentsSeparatedByString:@"&"];
    for (NSString *pair in pairs) {
        if (!pair.length) continue;
        NSRange eq = [pair rangeOfString:@"="];
        if (eq.location == NSNotFound) {
            [items addObject:[PCArgumentItem itemWithName:PCPercentDecode(pair) value:@"" source:source]];
        } else {
            NSString *k = PCPercentDecode([pair substringToIndex:eq.location]);
            NSString *v = PCPercentDecode([pair substringFromIndex:eq.location + 1]);
            [items addObject:[PCArgumentItem itemWithName:k value:v source:source]];
        }
    }
    return items;
}

- (NSArray *)parsedQueryArguments
{
    [self populateURLComponents];
    NSString *q = self.queryString;
    if (!q.length && self.url.length) {
        NSRange qMark = [self.url rangeOfString:@"?"];
        if (qMark.location != NSNotFound) {
            q = [self.url substringFromIndex:qMark.location + 1];
            NSRange hash = [q rangeOfString:@"#"];
            if (hash.location != NSNotFound) q = [q substringToIndex:hash.location];
        }
    }
    return [PCRequestRecord parseURLEncodedString:q source:@"Query"];
}

- (NSString *)headerValueCaseInsensitive:(NSString *)name inHeaders:(NSDictionary *)headers
{
    if (!headers || !name.length) return nil;
    NSString *lower = [name lowercaseString];
    for (id k in headers) {
        if ([[[k description] lowercaseString] isEqualToString:lower]) {
            return [headers[k] description];
        }
    }
    return nil;
}

- (NSArray *)parsedBodyArguments
{
    NSMutableArray *items = [NSMutableArray array];
    if (!self.requestBody.length) return items;

    NSData *bodyData = PCGunzipIfNeeded(self.requestBody);
    NSString *ct = [[self headerValueCaseInsensitive:@"Content-Type" inHeaders:self.requestHeaders] lowercaseString] ?: @"";
    NSString *bodyStr = [[NSString alloc] initWithData:bodyData encoding:NSUTF8StringEncoding];
    if (!bodyStr) {
        bodyStr = [[NSString alloc] initWithData:bodyData encoding:NSISOLatin1StringEncoding];
    }

    // 1. Try JSON if Content-Type says json or body starts with '{' or '['
    NSString *trimmed = [bodyStr stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if ([ct rangeOfString:@"json"].location != NSNotFound ||
        [trimmed hasPrefix:@"{"] || [trimmed hasPrefix:@"["]) {
        NSError *jsonErr = nil;
        id jsonObj = [NSJSONSerialization JSONObjectWithData:bodyData options:0 error:&jsonErr];
        if (jsonObj && !jsonErr) {
            PCFlattenJSON(jsonObj, @"", items);
            if (items.count > 0) return items;
        }
    }

    // 2. Try Binary / XML PropertyList (bplist00 or <?xml ... <plist)
    if ((bodyData.length >= 8 && memcmp(bodyData.bytes, "bplist00", 8) == 0) ||
        [ct rangeOfString:@"plist"].location != NSNotFound ||
        [trimmed rangeOfString:@"<plist"].location != NSNotFound) {
        id plistObj = [NSPropertyListSerialization propertyListWithData:bodyData options:0 format:NULL error:NULL];
        if (plistObj) {
            PCFlattenJSON(plistObj, @"", items);
            for (PCArgumentItem *it in items) it.source = @"Plist";
            if (items.count > 0) return items;
        }
    }

    // 3. Try multipart/form-data
    if ([ct rangeOfString:@"multipart/form-data"].location != NSNotFound && bodyStr.length) {
        NSArray *parts = [bodyStr componentsSeparatedByString:@"Content-Disposition:"];
        for (NSUInteger i = 1; i < parts.count; i++) {
            NSString *part = parts[i];
            NSRange nameRange = [part rangeOfString:@"name=\""];
            if (nameRange.location == NSNotFound) continue;
            NSString *afterName = [part substringFromIndex:NSMaxRange(nameRange)];
            NSRange endQuote = [afterName rangeOfString:@"\""];
            if (endQuote.location == NSNotFound) continue;
            NSString *fieldName = [afterName substringToIndex:endQuote.location];
            NSRange dblCRLF = [part rangeOfString:@"\r\n\r\n"];
            if (dblCRLF.location == NSNotFound) dblCRLF = [part rangeOfString:@"\n\n"];
            if (dblCRLF.location != NSNotFound) {
                NSString *valPart = [part substringFromIndex:NSMaxRange(dblCRLF)];
                NSRange boundary = [valPart rangeOfString:@"\r\n--"];
                if (boundary.location == NSNotFound) boundary = [valPart rangeOfString:@"\n--"];
                if (boundary.location != NSNotFound) valPart = [valPart substringToIndex:boundary.location];
                valPart = [valPart stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
                if (valPart.length > 240) valPart = [[valPart substringToIndex:240] stringByAppendingString:@"..."];
                [items addObject:[PCArgumentItem itemWithName:fieldName value:valPart source:@"Multipart"]];
            }
        }
        if (items.count > 0) return items;
    }

    // 4. Try application/x-www-form-urlencoded or key=value pairs
    if ([ct rangeOfString:@"form-urlencoded"].location != NSNotFound ||
        (trimmed.length > 0 && [trimmed rangeOfString:@"="].location != NSNotFound && [trimmed rangeOfString:@"\n"].location == NSNotFound)) {
        return [PCRequestRecord parseURLEncodedString:trimmed source:@"POST Form"];
    }

    return items;
}

- (NSArray *)parsedCookies
{
    NSMutableArray *items = [NSMutableArray array];
    NSString *reqCookie = [self headerValueCaseInsensitive:@"Cookie" inHeaders:self.requestHeaders];
    if (reqCookie.length) {
        for (NSString *part in [reqCookie componentsSeparatedByString:@";"]) {
            NSString *t = [part stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
            if (!t.length) continue;
            NSRange eq = [t rangeOfString:@"="];
            if (eq.location == NSNotFound) {
                [items addObject:[PCArgumentItem itemWithName:t value:@"" source:@"Cookie (Req)"]];
            } else {
                [items addObject:[PCArgumentItem itemWithName:[t substringToIndex:eq.location]
                                                        value:[t substringFromIndex:eq.location + 1]
                                                       source:@"Cookie (Req)"]];
            }
        }
    }
    NSString *respCookie = [self headerValueCaseInsensitive:@"Set-Cookie" inHeaders:self.responseHeaders];
    if (respCookie.length) {
        NSArray * parts = [respCookie componentsSeparatedByString:@";"];
        if (parts.count > 0) {
            NSString *first = [parts[0] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
            NSRange eq = [first rangeOfString:@"="];
            if (eq.location != NSNotFound) {
                [items addObject:[PCArgumentItem itemWithName:[first substringToIndex:eq.location]
                                                        value:[first substringFromIndex:eq.location + 1]
                                                       source:@"Set-Cookie (Resp)"]];
            }
        }
    }
    return items;
}

- (NSArray *)discoveredLinks
{
    NSMutableArray *links = [NSMutableArray array];
    NSMutableSet *seen = [NSMutableSet set];
    void (^addLink)(NSString *) = ^(NSString *u) {
        if (!u.length || [seen containsObject:u]) return;
        [seen addObject:u];
        [links addObject:u];
    };
    if (self.url.length) addLink(self.url);
    NSString *loc = [self headerValueCaseInsensitive:@"Location" inHeaders:self.responseHeaders];
    if (loc.length) addLink(loc);

    NSString *respText = [self rawResponseBodyText];
    if (respText.length) {
        NSRegularExpression *re = [NSRegularExpression regularExpressionWithPattern:@"https?://[A-Za-z0-9._~:/?#\\[\\]@!$&'()*+,;=%-]+"
                                                                            options:NSRegularExpressionCaseInsensitive
                                                                              error:NULL];
        NSUInteger maxScan = MIN((NSUInteger)32768, respText.length);
        NSArray *matches = [re matchesInString:respText options:0 range:NSMakeRange(0, maxScan)];
        for (NSTextCheckingResult *m in matches) {
            NSString *found = [respText substringWithRange:m.range];
            while ([found hasSuffix:@"\""] || [found hasSuffix:@"'"] || [found hasSuffix:@","] || [found hasSuffix:@")"]) {
                found = [found substringToIndex:found.length - 1];
            }
            addLink(found);
            if (links.count >= 40) break;
        }
    }
    return links;
}

- (NSString *)argumentsSummaryLine
{
    NSMutableArray *all = [NSMutableArray arrayWithArray:[self parsedQueryArguments]];
    [all addObjectsFromArray:[self parsedBodyArguments]];
    if (all.count == 0) {
        if (self.tlsSNI.length) return [NSString stringWithFormat:@"SNI: %@ (%@)", self.tlsSNI, self.tlsVersion ?: @"TLS"];
        if (self.errorText.length) return self.errorText;
        return @"";
    }
    NSMutableArray *snippets = [NSMutableArray array];
    for (NSUInteger i = 0; i < MIN((NSUInteger)3, all.count); i++) {
        PCArgumentItem *item = all[i];
        NSString *v = item.value ?: @"";
        if (v.length > 22) v = [[v substringToIndex:22] stringByAppendingString:@".."];
        [snippets addObject:[NSString stringWithFormat:@"%@=%@", item.name, v]];
    }
    return [NSString stringWithFormat:@"(%lu) %@", (unsigned long)all.count, [snippets componentsJoinedByString:@" & "]];
}

+ (NSString *)prettyPrintedData:(NSData *)rawData
{
    if (!rawData.length) return @"";
    NSData *data = PCGunzipIfNeeded(rawData);
    NSError *err = nil;
    id jsonObj = [NSJSONSerialization JSONObjectWithData:data options:0 error:&err];
    if (jsonObj && !err && [NSJSONSerialization isValidJSONObject:jsonObj]) {
        NSData *pretty = [NSJSONSerialization dataWithJSONObject:jsonObj options:NSJSONWritingPrettyPrinted error:&err];
        if (pretty.length) {
            NSString *s = [[NSString alloc] initWithData:pretty encoding:NSUTF8StringEncoding];
            if (s.length) return s;
        }
    }
    if (data.length >= 8 && memcmp(data.bytes, "bplist00", 8) == 0) {
        id plistObj = [NSPropertyListSerialization propertyListWithData:data options:0 format:NULL error:NULL];
        if (plistObj) {
            NSData *xmlData = [NSPropertyListSerialization dataWithPropertyList:plistObj
                                                                         format:NSPropertyListXMLFormat_v1_0
                                                                        options:0
                                                                          error:NULL];
            if (xmlData.length) {
                NSString *xmlStr = [[NSString alloc] initWithData:xmlData encoding:NSUTF8StringEncoding];
                if (xmlStr.length) return xmlStr;
            }
            return [plistObj description];
        }
    }
    NSString *utf8 = [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
    if (utf8) return utf8;
    NSString *latin = [[NSString alloc] initWithData:data encoding:NSISOLatin1StringEncoding];
    if (latin) return latin;
    return [self hexDumpForData:data maxBytes:4096];
}

- (NSString *)prettyRequestBody
{
    return [PCRequestRecord prettyPrintedData:self.requestBody];
}

- (NSString *)prettyResponseBody
{
    return [PCRequestRecord prettyPrintedData:self.responseBody];
}

- (NSString *)rawRequestBodyText
{
    if (!self.requestBody.length) return @"";
    NSData *data = PCGunzipIfNeeded(self.requestBody);
    NSString *s = [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
    if (!s) s = [[NSString alloc] initWithData:data encoding:NSISOLatin1StringEncoding];
    return s ?: @"";
}

- (NSString *)rawResponseBodyText
{
    if (!self.responseBody.length) return @"";
    NSData *data = PCGunzipIfNeeded(self.responseBody);
    NSString *s = [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
    if (!s) s = [[NSString alloc] initWithData:data encoding:NSISOLatin1StringEncoding];
    return s ?: @"";
}

+ (NSString *)hexDumpForData:(NSData *)data maxBytes:(NSUInteger)maxBytes
{
    if (!data.length) return @"";
    const uint8_t *bytes = (const uint8_t *)data.bytes;
    NSUInteger len = MIN(data.length, maxBytes);
    NSMutableString *out = [NSMutableString stringWithCapacity:len * 4];
    for (NSUInteger offset = 0; offset < len; offset += 16) {
        [out appendFormat:@"%04lx: ", (unsigned long)offset];
        for (NSUInteger i = 0; i < 16; i++) {
            if (offset + i < len) [out appendFormat:@"%02x ", bytes[offset + i]];
            else [out appendString:@"   "];
        }
        [out appendString:@" |"];
        for (NSUInteger i = 0; i < 16 && offset + i < len; i++) {
            uint8_t c = bytes[offset + i];
            [out appendFormat:@"%c", (c >= 32 && c < 127) ? (char)c : '.'];
        }
        [out appendString:@"|\n"];
    }
    if (data.length > maxBytes) {
        [out appendFormat:@"... (%lu bytes total)\n", (unsigned long)data.length];
    }
    return out;
}

- (NSString *)curlCommand
{
    [self populateURLComponents];
    NSMutableString *cmd = [NSMutableString stringWithFormat:@"curl -i -X %@", self.method ?: @"GET"];
    for (id k in self.requestHeaders) {
        NSString *key = [k description];
        NSString *val = [[self.requestHeaders[k] description] stringByReplacingOccurrencesOfString:@"'" withString:@"'\\''"];
        [cmd appendFormat:@" \\\n  -H '%@: %@'", key, val];
    }
    if (self.requestBody.length) {
        NSString *bodyStr = [self rawRequestBodyText];
        if (bodyStr.length) {
            NSString *escaped = [bodyStr stringByReplacingOccurrencesOfString:@"'" withString:@"'\\''"];
            [cmd appendFormat:@" \\\n  --data-raw '%@'", escaped];
        }
    }
    NSString *u = [(self.url ?: @"") stringByReplacingOccurrencesOfString:@"'" withString:@"'\\''"];
    [cmd appendFormat:@" \\\n  '%@'", u];
    return cmd;
}

- (NSString *)fullTextReport
{
    [self populateURLComponents];
    NSMutableString *r = [NSMutableString string];
    [r appendFormat:@"=== PCAPiOS Request Report ===\n"];
    [r appendFormat:@"App: %@ (%@)\n", self.appName ?: @"Unknown", self.appBundleId ?: @"unknown"];
    [r appendFormat:@"Source: %@\n", self.captureSource ?: @"Hook"];
    [r appendFormat:@"Request: %@ %@\n", self.method ?: @"GET", self.url ?: @""];
    [r appendFormat:@"Status: %ld %@\n", (long)self.statusCode, self.errorText ?: @""];
    [r appendFormat:@"Duration: %ld ms | Sent: %lld B | Received: %lld B\n\n", (long)self.durationMs, self.bytesSent, self.bytesReceived];

    NSArray *qArgs = [self parsedQueryArguments];
    if (qArgs.count) {
        [r appendString:@"--- URL Query Arguments ---\n"];
        for (PCArgumentItem *it in qArgs) [r appendFormat:@"  %@ = %@\n", it.name, it.value];
        [r appendString:@"\n"];
    }
    NSArray *bArgs = [self parsedBodyArguments];
    if (bArgs.count) {
        [r appendString:@"--- Body Arguments & Values ---\n"];
        for (PCArgumentItem *it in bArgs) [r appendFormat:@"  [%@] %@ = %@\n", it.source, it.name, it.value];
        [r appendString:@"\n"];
    }
    if (self.requestHeaders.count) {
        [r appendString:@"--- Request Headers ---\n"];
        for (id k in self.requestHeaders) [r appendFormat:@"  %@: %@\n", k, self.requestHeaders[k]];
        [r appendString:@"\n"];
    }
    if (self.requestBody.length) {
        [r appendFormat:@"--- Request Body (%lu bytes) ---\n%@\n\n", (unsigned long)self.requestBody.length, [self prettyRequestBody]];
    }
    if (self.responseHeaders.count) {
        [r appendString:@"--- Response Headers ---\n"];
        for (id k in self.responseHeaders) [r appendFormat:@"  %@: %@\n", k, self.responseHeaders[k]];
        [r appendString:@"\n"];
    }
    if (self.responseBody.length) {
        [r appendFormat:@"--- Response Body (%lu bytes) ---\n%@\n\n", (unsigned long)self.responseBody.length, [self prettyResponseBody]];
    }
    [r appendFormat:@"--- cURL ---\n%@\n", [self curlCommand]];
    return r;
}

#pragma mark - Base64 (iOS 5.0+ safe)

static const char kB64Table[] = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";

+ (NSString *)base64EncodeData:(NSData *)data
{
    if (!data.length) return @"";
    const uint8_t *inBytes = (const uint8_t *)data.bytes;
    NSUInteger inLen = data.length;
    NSUInteger outCap = ((inLen + 2) / 3) * 4;
    char *outBuf = (char *)malloc(outCap + 1);
    if (!outBuf) return @"";
    NSUInteger j = 0;
    for (NSUInteger i = 0; i < inLen; i += 3) {
        uint32_t v = ((uint32_t)inBytes[i]) << 16;
        if (i + 1 < inLen) v |= ((uint32_t)inBytes[i + 1]) << 8;
        if (i + 2 < inLen) v |= (uint32_t)inBytes[i + 2];
        outBuf[j++] = kB64Table[(v >> 18) & 0x3F];
        outBuf[j++] = kB64Table[(v >> 12) & 0x3F];
        outBuf[j++] = (i + 1 < inLen) ? kB64Table[(v >> 6) & 0x3F] : '=';
        outBuf[j++] = (i + 2 < inLen) ? kB64Table[v & 0x3F] : '=';
    }
    outBuf[j] = '\0';
    NSString *res = [NSString stringWithUTF8String:outBuf];
    free(outBuf);
    return res ?: @"";
}

+ (NSData *)base64DecodeString:(NSString *)str
{
    if (!str.length) return nil;
    const char *cstr = [str UTF8String];
    if (!cstr) return nil;
    size_t len = strlen(cstr);
    uint8_t *out = (uint8_t *)malloc(len);
    if (!out) return nil;
    size_t outLen = 0;
    uint32_t accum = 0;
    int bits = 0;
    for (size_t i = 0; i < len; i++) {
        unsigned char c = (unsigned char)cstr[i];
        int val = -1;
        if (c >= 'A' && c <= 'Z') val = c - 'A';
        else if (c >= 'a' && c <= 'z') val = c - 'a' + 26;
        else if (c >= '0' && c <= '9') val = c - '0' + 52;
        else if (c == '+') val = 62;
        else if (c == '/') val = 63;
        else if (c == '=') break;
        if (val < 0) continue;
        accum = (accum << 6) | (uint32_t)val;
        bits += 6;
        if (bits >= 8) {
            bits -= 8;
            out[outLen++] = (uint8_t)((accum >> bits) & 0xFF);
        }
    }
    NSData *data = [NSData dataWithBytes:out length:outLen];
    free(out);
    return data;
}

- (NSDictionary *)toDictionary
{
    [self populateURLComponents];
    NSMutableDictionary *d = [NSMutableDictionary dictionary];
    d[@"id"] = self.recordId ?: @"";
    d[@"timestamp"] = @(self.timestamp);
    d[@"durationMs"] = @(self.durationMs);
    d[@"appBundleId"] = self.appBundleId ?: @"";
    d[@"appName"] = self.appName ?: @"";
    d[@"pid"] = @(self.pid);
    d[@"captureSource"] = self.captureSource ?: @"Substrate Hook";
    d[@"method"] = self.method ?: @"GET";
    d[@"url"] = self.url ?: @"";
    d[@"scheme"] = self.scheme ?: @"http";
    d[@"host"] = self.host ?: @"";
    d[@"port"] = @(self.port);
    d[@"path"] = self.path ?: @"/";
    d[@"queryString"] = self.queryString ?: @"";
    d[@"requestHeaders"] = self.requestHeaders ?: @{};
    if (self.requestBody.length) {
        d[@"requestBodyB64"] = [PCRequestRecord base64EncodeData:self.requestBody];
    }
    d[@"statusCode"] = @(self.statusCode);
    d[@"errorText"] = self.errorText ?: @"";
    d[@"responseHeaders"] = self.responseHeaders ?: @{};
    if (self.responseBody.length) {
        d[@"responseBodyB64"] = [PCRequestRecord base64EncodeData:self.responseBody];
    }
    d[@"mimeType"] = self.mimeType ?: @"";
    d[@"tlsVersion"] = self.tlsVersion ?: @"";
    d[@"tlsSNI"] = self.tlsSNI ?: @"";
    d[@"cipherSuite"] = self.cipherSuite ?: @"";
    d[@"bytesSent"] = @(self.bytesSent);
    d[@"bytesReceived"] = @(self.bytesReceived);
    return d;
}

+ (instancetype)fromDictionary:(NSDictionary *)dict
{
    if (![dict isKindOfClass:[NSDictionary class]]) return nil;
    PCRequestRecord *r = [[PCRequestRecord alloc] init];
    NSString *recId = PCStr(dict[@"recordId"]) ?: PCStr(dict[@"id"]);
    if ([recId length]) r.recordId = recId;
    if (dict[@"timestamp"]) r.timestamp = [dict[@"timestamp"] doubleValue];
    r.durationMs = PCInt(dict[@"durationMs"]);
    r.appBundleId = PCStr(dict[@"appBundleId"]) ?: @"";
    r.appName = PCStr(dict[@"appName"]) ?: @"";
    r.pid = PCInt(dict[@"pid"]);
    r.captureSource = PCStr(dict[@"captureSource"]) ?: @"Substrate Hook";
    r.method = PCStr(dict[@"method"]) ?: @"GET";
    r.url = PCStr(dict[@"url"]) ?: @"";
    r.scheme = PCStr(dict[@"scheme"]) ?: @"";
    r.host = PCStr(dict[@"host"]) ?: @"";
    r.port = PCInt(dict[@"port"]);
    r.path = PCStr(dict[@"path"]) ?: @"";
    r.queryString = PCStr(dict[@"queryString"]) ?: @"";
    r.requestHeaders = PCDict(dict[@"requestHeaders"]) ?: @{};
    NSString *reqB64 = PCStr(dict[@"requestBodyBase64"]) ?: PCStr(dict[@"requestBodyB64"]);
    if (reqB64.length) {
        r.requestBody = [PCRequestRecord base64DecodeString:reqB64];
    } else if ([PCStr(dict[@"requestBody"]) length]) {
        r.requestBody = [PCStr(dict[@"requestBody"]) dataUsingEncoding:NSUTF8StringEncoding];
    }
    r.statusCode = PCInt(dict[@"statusCode"]);
    r.errorText = PCStr(dict[@"errorText"]) ?: @"";
    r.responseHeaders = PCDict(dict[@"responseHeaders"]) ?: @{};
    NSString *respB64 = PCStr(dict[@"responseBodyBase64"]) ?: PCStr(dict[@"responseBodyB64"]);
    if (respB64.length) {
        r.responseBody = [PCRequestRecord base64DecodeString:respB64];
    } else if ([PCStr(dict[@"responseBody"]) length]) {
        r.responseBody = [PCStr(dict[@"responseBody"]) dataUsingEncoding:NSUTF8StringEncoding];
    }
    r.mimeType = PCStr(dict[@"mimeType"]) ?: @"";
    r.tlsVersion = PCStr(dict[@"tlsVersion"]) ?: @"";
    r.tlsSNI = PCStr(dict[@"tlsSNI"]) ?: @"";
    r.cipherSuite = PCStr(dict[@"cipherSuite"]) ?: @"";
    r.bytesSent = [dict[@"bytesSent"] longLongValue];
    r.bytesReceived = [dict[@"bytesReceived"] longLongValue];
    [r populateURLComponents];
    if (r.bytesSent <= 0 && r.requestBody.length) r.bytesSent = (long long)r.requestBody.length + 180;
    if (r.bytesReceived <= 0 && r.responseBody.length) r.bytesReceived = (long long)r.responseBody.length + 160;
    return r;
}

@end
