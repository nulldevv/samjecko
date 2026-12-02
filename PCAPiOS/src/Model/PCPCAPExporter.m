#import "PCPCAPExporter.h"
#import "PCRequestRecord.h"
#import "PCCommon.h"
#include <arpa/inet.h>

#pragma pack(push, 1)
typedef struct {
    uint32_t magic_number;   /* 0xa1b2c3d4 */
    uint16_t version_major;  /* 2 */
    uint16_t version_minor;  /* 4 */
    int32_t  thiszone;       /* 0 */
    uint32_t sigfigs;        /* 0 */
    uint32_t snaplen;        /* 65535 */
    uint32_t network;        /* 101 = LINKTYPE_RAW (Raw IPv4) */
} pcap_hdr_t;

typedef struct {
    uint32_t ts_sec;
    uint32_t ts_usec;
    uint32_t incl_len;
    uint32_t orig_len;
} pcaprec_hdr_t;

typedef struct {
    uint8_t  ver_ihl;        /* 0x45 */
    uint8_t  tos;
    uint16_t total_len;
    uint16_t ident;
    uint16_t flags_frag;
    uint8_t  ttl;
    uint8_t  proto;          /* 6 = TCP */
    uint16_t checksum;
    uint32_t saddr;
    uint32_t daddr;
} ipv4_hdr_t;

typedef struct {
    uint16_t sport;
    uint16_t dport;
    uint32_t seq;
    uint32_t ack;
    uint8_t  data_off;       /* 0x50 = 20 bytes */
    uint8_t  flags;
    uint16_t window;
    uint16_t checksum;
    uint16_t urg_ptr;
} tcp_hdr_t;
#pragma pack(pop)

static uint16_t PCIPv4Checksum(const void *data, size_t len)
{
    const uint16_t *words = (const uint16_t *)data;
    uint32_t sum = 0;
    while (len > 1) {
        sum += *words++;
        len -= 2;
    }
    if (len == 1) {
        sum += *(const uint8_t *)words;
    }
    while (sum >> 16) {
        sum = (sum & 0xFFFF) + (sum >> 16);
    }
    return (uint16_t)(~sum);
}

static void PCAppendPCAPPacket(NSMutableData *out,
                               NSTimeInterval ts,
                               uint32_t srcIP, uint32_t dstIP,
                               uint16_t srcPort, uint16_t dstPort,
                               uint32_t seq, uint32_t ack,
                               uint8_t tcpFlags,
                               const uint8_t *payload, size_t payloadLen,
                               uint16_t ipId)
{
    if (payloadLen > 60000) payloadLen = 60000;
    size_t ipTotal = sizeof(ipv4_hdr_t) + sizeof(tcp_hdr_t) + payloadLen;

    ipv4_hdr_t ip;
    memset(&ip, 0, sizeof(ip));
    ip.ver_ihl = 0x45;
    ip.tos = 0;
    ip.total_len = htons((uint16_t)ipTotal);
    ip.ident = htons(ipId);
    ip.flags_frag = htons(0x4000); // Don't Fragment
    ip.ttl = 64;
    ip.proto = 6; // TCP
    ip.saddr = srcIP;
    ip.daddr = dstIP;
    ip.checksum = 0;
    ip.checksum = PCIPv4Checksum(&ip, sizeof(ip));

    tcp_hdr_t tcp;
    memset(&tcp, 0, sizeof(tcp));
    tcp.sport = htons(srcPort);
    tcp.dport = htons(dstPort);
    tcp.seq = htonl(seq);
    tcp.ack = htonl(ack);
    tcp.data_off = 0x50;
    tcp.flags = tcpFlags;
    tcp.window = htons(32768);
    tcp.checksum = 0;
    tcp.urg_ptr = 0;

    if (ts <= 0) ts = [[NSDate date] timeIntervalSince1970];
    uint32_t sec = (uint32_t)ts;
    uint32_t usec = (uint32_t)((ts - (double)sec) * 1000000.0);

    pcaprec_hdr_t rec;
    rec.ts_sec = sec;
    rec.ts_usec = usec;
    rec.incl_len = (uint32_t)ipTotal;
    rec.orig_len = (uint32_t)ipTotal;

    [out appendBytes:&rec length:sizeof(rec)];
    [out appendBytes:&ip length:sizeof(ip)];
    [out appendBytes:&tcp length:sizeof(tcp)];
    if (payload && payloadLen > 0) {
        [out appendBytes:payload length:payloadLen];
    }
}

@implementation PCPCAPExporter

+ (NSData *)pcapDataForRecords:(NSArray *)records
{
    NSMutableData *pcap = [NSMutableData data];
    pcap_hdr_t hdr;
    hdr.magic_number = 0xa1b2c3d4;
    hdr.version_major = 2;
    hdr.version_minor = 4;
    hdr.thiszone = 0;
    hdr.sigfigs = 0;
    hdr.snaplen = 65535;
    hdr.network = 101; // LINKTYPE_RAW (IPv4)
    [pcap appendBytes:&hdr length:sizeof(hdr)];

    uint32_t clientIP = htonl(0x0A000002); // 10.0.0.2 (Device)
    uint16_t ipIdent = 100;
    uint16_t baseSport = 49152;

    for (PCRequestRecord *r in records) {
        [r populateURLComponents];
        // Deterministic pseudo-IP per host for clear Wireshark conversation separation
        NSUInteger hHash = [r.host ?: @"server" hash];
        uint32_t serverIP = htonl(0x5D000000 | ((uint32_t)hHash & 0x00FFFFFF));
        uint16_t sport = baseSport++;
        if (baseSport > 65000) baseSport = 49152;
        uint16_t dport = (uint16_t)(r.port > 0 ? r.port : 80);

        // Build HTTP request payload
        NSMutableString *reqHead = [NSMutableString string];
        NSString *fullPath = r.path.length ? r.path : @"/";
        if (r.queryString.length && [fullPath rangeOfString:@"?"].location == NSNotFound) {
            fullPath = [NSString stringWithFormat:@"%@?%@", fullPath, r.queryString];
        }
        [reqHead appendFormat:@"%@ %@ HTTP/1.1\r\n", r.method ?: @"GET", fullPath];
        [reqHead appendFormat:@"Host: %@\r\n", r.host ?: @"unknown"];
        if (r.appBundleId.length) {
            [reqHead appendFormat:@"X-PCAPiOS-App: %@ (%@)\r\n", r.appName ?: r.appBundleId, r.appBundleId];
        }
        for (id k in r.requestHeaders) {
            if ([[[k description] lowercaseString] isEqualToString:@"host"]) continue;
            [reqHead appendFormat:@"%@: %@\r\n", k, r.requestHeaders[k]];
        }
        if (r.requestBody.length) {
            [reqHead appendFormat:@"Content-Length: %lu\r\n", (unsigned long)r.requestBody.length];
        }
        [reqHead appendString:@"\r\n"];

        NSMutableData *reqPayload = [NSMutableData dataWithData:[reqHead dataUsingEncoding:NSUTF8StringEncoding]];
        if (r.requestBody.length) [reqPayload appendData:r.requestBody];

        // Build HTTP response payload
        NSMutableString *respHead = [NSMutableString string];
        NSInteger st = r.statusCode > 0 ? r.statusCode : (r.errorText.length ? 502 : 200);
        [respHead appendFormat:@"HTTP/1.1 %ld %@\r\n", (long)st, (st == 200 ? @"OK" : @"Response")];
        for (id k in r.responseHeaders) {
            if ([[[k description] lowercaseString] isEqualToString:@"transfer-encoding"]) continue;
            [respHead appendFormat:@"%@: %@\r\n", k, r.responseHeaders[k]];
        }
        if (r.errorText.length) {
            [respHead appendFormat:@"X-PCAPiOS-Error: %@\r\n", r.errorText];
        }
        [respHead appendFormat:@"Content-Length: %lu\r\n\r\n", (unsigned long)r.responseBody.length];
        NSMutableData *respPayload = [NSMutableData dataWithData:[respHead dataUsingEncoding:NSUTF8StringEncoding]];
        if (r.responseBody.length) [respPayload appendData:r.responseBody];

        NSTimeInterval t0 = r.timestamp > 0 ? r.timestamp : [[NSDate date] timeIntervalSince1970];
        NSTimeInterval t1 = t0 + ((double)MAX(1, r.durationMs) / 1000.0);
        uint32_t cSeq = 1000;
        uint32_t sSeq = 5000;

        // TCP 3-way handshake + PSH/ACK Request + PSH/ACK Response + FIN
        PCAppendPCAPPacket(pcap, t0, clientIP, serverIP, sport, dport, cSeq, 0, 0x02 /* SYN */, NULL, 0, ipIdent++);
        cSeq += 1;
        PCAppendPCAPPacket(pcap, t0 + 0.001, serverIP, clientIP, dport, sport, sSeq, cSeq, 0x12 /* SYN+ACK */, NULL, 0, ipIdent++);
        sSeq += 1;
        PCAppendPCAPPacket(pcap, t0 + 0.002, clientIP, serverIP, sport, dport, cSeq, sSeq, 0x10 /* ACK */, NULL, 0, ipIdent++);

        PCAppendPCAPPacket(pcap, t0 + 0.003, clientIP, serverIP, sport, dport, cSeq, sSeq, 0x18 /* PSH+ACK */,
                           (const uint8_t *)reqPayload.bytes, reqPayload.length, ipIdent++);
        cSeq += (uint32_t)reqPayload.length;

        PCAppendPCAPPacket(pcap, t1, serverIP, clientIP, dport, sport, sSeq, cSeq, 0x18 /* PSH+ACK */,
                           (const uint8_t *)respPayload.bytes, respPayload.length, ipIdent++);
        sSeq += (uint32_t)respPayload.length;

        PCAppendPCAPPacket(pcap, t1 + 0.001, clientIP, serverIP, sport, dport, cSeq, sSeq, 0x11 /* FIN+ACK */, NULL, 0, ipIdent++);
    }

    return pcap;
}

+ (NSData *)harDataForRecords:(NSArray *)records
{
    NSMutableArray *entries = [NSMutableArray arrayWithCapacity:records.count];
    NSDateFormatter *iso = [[NSDateFormatter alloc] init];
    iso.locale = [[NSLocale alloc] initWithLocaleIdentifier:@"en_US_POSIX"];
    iso.timeZone = [NSTimeZone timeZoneWithAbbreviation:@"UTC"];
    iso.dateFormat = @"yyyy-MM-dd'T'HH:mm:ss.SSS'Z'";

    for (PCRequestRecord *r in records) {
        [r populateURLComponents];
        NSMutableArray *qList = [NSMutableArray array];
        for (PCArgumentItem *it in [r parsedQueryArguments]) {
            [qList addObject:@{@"name": it.name ?: @"", @"value": it.value ?: @""}];
        }
        NSMutableArray *reqHdrs = [NSMutableArray array];
        for (id k in r.requestHeaders) {
            [reqHdrs addObject:@{@"name": [k description], @"value": [r.requestHeaders[k] description] ?: @""}];
        }
        NSMutableArray *respHdrs = [NSMutableArray array];
        for (id k in r.responseHeaders) {
            [respHdrs addObject:@{@"name": [k description], @"value": [r.responseHeaders[k] description] ?: @""}];
        }
        NSMutableDictionary *reqDict = [NSMutableDictionary dictionaryWithDictionary:@{
            @"method": r.method ?: @"GET",
            @"url": r.url ?: @"",
            @"httpVersion": @"HTTP/1.1",
            @"cookies": @[],
            @"headers": reqHdrs,
            @"queryString": qList,
            @"headersSize": @(-1),
            @"bodySize": @(r.requestBody.length)
        }];
        if (r.requestBody.length) {
            NSMutableArray *params = [NSMutableArray array];
            for (PCArgumentItem *it in [r parsedBodyArguments]) {
                [params addObject:@{@"name": it.name ?: @"", @"value": it.value ?: @""}];
            }
            reqDict[@"postData"] = @{
                @"mimeType": r.requestHeaders[@"Content-Type"] ?: @"application/octet-stream",
                @"text": [r rawRequestBodyText] ?: @"",
                @"params": params
            };
        }
        NSDictionary *respDict = @{
            @"status": @(r.statusCode),
            @"statusText": r.errorText.length ? r.errorText : @"OK",
            @"httpVersion": @"HTTP/1.1",
            @"cookies": @[],
            @"headers": respHdrs,
            @"content": @{
                @"size": @(r.responseBody.length),
                @"mimeType": r.mimeType.length ? r.mimeType : @"text/plain",
                @"text": [r rawResponseBodyText] ?: @""
            },
            @"redirectURL": @"",
            @"headersSize": @(-1),
            @"bodySize": @(r.responseBody.length)
        };
        NSString *started = [iso stringFromDate:[NSDate dateWithTimeIntervalSince1970:r.timestamp]];
        [entries addObject:@{
            @"startedDateTime": started ?: @"2026-10-28T00:00:00.000Z",
            @"time": @(r.durationMs),
            @"_appBundleId": r.appBundleId ?: @"",
            @"_appName": r.appName ?: @"",
            @"_captureSource": r.captureSource ?: @"",
            @"request": reqDict,
            @"response": respDict,
            @"cache": @{},
            @"timings": @{@"send": @(1), @"wait": @(MAX(0, r.durationMs - 2)), @"receive": @(1)}
        }];
    }
    NSDictionary *har = @{
        @"log": @{
            @"version": @"1.2",
            @"creator": @{@"name": @"PCAPiOS", @"version": PCVersion},
            @"entries": entries
        }
    };
    return [NSJSONSerialization dataWithJSONObject:har options:NSJSONWritingPrettyPrinted error:NULL];
}

+ (NSData *)jsonDataForRecords:(NSArray *)records
{
    NSMutableArray *arr = [NSMutableArray arrayWithCapacity:records.count];
    for (PCRequestRecord *r in records) {
        [arr addObject:[r toDictionary]];
    }
    return [NSJSONSerialization dataWithJSONObject:arr options:NSJSONWritingPrettyPrinted error:NULL];
}

+ (NSString *)curlScriptForRecords:(NSArray *)records
{
    NSMutableString *s = [NSMutableString stringWithString:@"#!/bin/sh\n# Generated by PCAPiOS\n\n"];
    for (PCRequestRecord *r in records) {
        [s appendFormat:@"# [%@] %@ %@ (%ld)\n", r.appName.length ? r.appName : (r.appBundleId ?: @"App"), r.method, r.url, (long)r.statusCode];
        [s appendFormat:@"%@\n\n", [r curlCommand]];
    }
    return s;
}

+ (NSString *)exportDirectory
{
    NSArray *paths = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES);
    NSString *docs = [paths firstObject] ?: PCSpoolDirectory();
    [[NSFileManager defaultManager] createDirectoryAtPath:docs withIntermediateDirectories:YES attributes:nil error:NULL];
    return docs;
}

+ (NSString *)writeExportData:(NSData *)data extension:(NSString *)ext error:(NSError **)error
{
    NSDateFormatter *df = [[NSDateFormatter alloc] init];
    df.locale = [[NSLocale alloc] initWithLocaleIdentifier:@"en_US_POSIX"];
    df.dateFormat = @"yyyyMMdd-HHmmss";
    NSString *stamp = [df stringFromDate:[NSDate date]];
    NSString *fileName = [NSString stringWithFormat:@"PCAPiOS-%@.%@", stamp, ext ?: @"pcap"];
    NSString *path = [[self exportDirectory] stringByAppendingPathComponent:fileName];
    if (![data writeToFile:path options:NSDataWritingAtomic error:error]) {
        // Fallback to spool directory if Documents is not writable
        path = [PCSpoolDirectory() stringByAppendingPathComponent:fileName];
        [data writeToFile:path options:NSDataWritingAtomic error:error];
    }
    return path;
}

@end
