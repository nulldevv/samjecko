#pragma clang diagnostic ignored "-Wunguarded-availability"
#import "TSCommon.h"
#import <mach/mach_time.h>

NSString * const TSErrorDomain = @"com.ios6.tailscale.error";
NSString * const TSThemeDidChangeNotification = @"TSThemeDidChangeNotification";
extern NSString * const TSSettingsDidChangeNotification = @"TSSettingsDidChangeNotification";
NSString * const TSNodesDidUpdateNotification = @"TSNodesDidUpdateNotification";
NSString * const TSAccountDidChangeNotification = @"TSAccountDidChangeNotification";

NSError *TSMakeError(NSInteger code, NSString *message)
{
    NSDictionary *userInfo = message ? @{ NSLocalizedDescriptionKey: message } : nil;
    return [NSError errorWithDomain:TSErrorDomain code:code userInfo:userInfo];
}

NSString *TSAppVersion(void)
{
    return @"1.0.0";
}

uint64_t TSMonotonicMicros(void)
{
    static mach_timebase_info_data_t timebase;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        mach_timebase_info(&timebase);
    });
    uint64_t now = mach_absolute_time();
    return (now * timebase.numer) / (timebase.denom * 1000);
}

NSString *TSFormatBytes(unsigned long long bytes)
{
    if (bytes < 1024) return [NSString stringWithFormat:@"%llu B", bytes];
    if (bytes < 1024 * 1024) return [NSString stringWithFormat:@"%.1f KB", (double)bytes / 1024.0];
    if (bytes < 1024 * 1024 * 1024) return [NSString stringWithFormat:@"%.1f MB", (double)bytes / (1024.0 * 1024.0)];
    return [NSString stringWithFormat:@"%.2f GB", (double)bytes / (1024.0 * 1024.0 * 1024.0)];
}

NSString *TSFormatRelativeDate(NSDate *date)
{
    if (!date) return L(@"Never");
    NSTimeInterval diff = -[date timeIntervalSinceNow];
    if (diff < 0) diff = 0;
    if (diff < 60) return L(@"Just now");
    if (diff < 3600) {
        NSInteger m = (NSInteger)(diff / 60);
        return [NSString stringWithFormat:L(@"%ldm ago"), (long)m];
    }
    if (diff < 86400) {
        NSInteger h = (NSInteger)(diff / 3600);
        return [NSString stringWithFormat:L(@"%ldh ago"), (long)h];
    }
    NSInteger d = (NSInteger)(diff / 86400);
    return [NSString stringWithFormat:L(@"%ldd ago"), (long)d];
}

NSString *TSHexString(NSData *data)
{
    const unsigned char *bytes = (const unsigned char *)data.bytes;
    NSUInteger len = data.length;
    NSMutableString *hex = [NSMutableString stringWithCapacity:len * 2];
    for (NSUInteger i = 0; i < len; i++) {
        [hex appendFormat:@"%02X", bytes[i]];
    }
    return hex;
}

NSData *TSDataFromHex(NSString *hex)
{
    NSString *clean = [[hex stringByReplacingOccurrencesOfString:@" " withString:@""] lowercaseString];
    NSUInteger len = clean.length;
    if (len % 2 != 0) return nil;
    NSMutableData *data = [NSMutableData dataWithCapacity:len / 2];
    for (NSUInteger i = 0; i < len; i += 2) {
        unsigned int byte;
        NSScanner *scanner = [NSScanner scannerWithString:[clean substringWithRange:NSMakeRange(i, 2)]];
        if (![scanner scanHexInt:&byte]) return nil;
        uint8_t b = (uint8_t)byte;
        [data appendBytes:&b length:1];
    }
    return data;
}
