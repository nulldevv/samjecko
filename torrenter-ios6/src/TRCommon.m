#import "TRCommon.h"
#import <CommonCrypto/CommonDigest.h>
#import <mach/mach_time.h>

NSString * const TRErrorDomain = @"com.ios6.torrenter";
NSString * const TRThemeDidChangeNotification = @"TRThemeDidChangeNotification";
NSString * const TRSettingsDidChangeNotification = @"TRSettingsDidChangeNotification";
NSString * const TRTorrentsUpdatedNotification = @"TRTorrentsUpdatedNotification";
NSString * const TRTorrentStatusDidChangeNotification = @"TRTorrentStatusDidChangeNotification";

NSError *TRMakeError(NSInteger code, NSString *message)
{
    NSDictionary *userInfo = message ? @{ NSLocalizedDescriptionKey: message } : nil;
    return [NSError errorWithDomain:TRErrorDomain code:code userInfo:userInfo];
}

NSString *TRAppVersion(void)
{
    NSString *ver = [[NSBundle mainBundle] objectForInfoDictionaryKey:@"CFBundleShortVersionString"];
    return ver ?: @"0.1.0";
}

uint64_t TRMonotonicMicros(void)
{
    static mach_timebase_info_data_t timebase;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        mach_timebase_info(&timebase);
    });
    uint64_t t = mach_absolute_time();
    return (t * timebase.numer) / (timebase.denom * 1000ULL);
}

NSString *TRFormatBytes(unsigned long long bytes)
{
    if (bytes < 1024ULL) return [NSString stringWithFormat:@"%llu B", bytes];
    if (bytes < 1024ULL * 1024ULL) return [NSString stringWithFormat:@"%.1f KB", bytes / 1024.0];
    if (bytes < 1024ULL * 1024ULL * 1024ULL) return [NSString stringWithFormat:@"%.1f MB", bytes / (1024.0 * 1024.0)];
    return [NSString stringWithFormat:@"%.2f GB", bytes / (1024.0 * 1024.0 * 1024.0)];
}

NSString *TRFormatSpeed(double bytesPerSec)
{
    if (bytesPerSec <= 0) return @"0 B/s";
    if (bytesPerSec < 1024.0) return [NSString stringWithFormat:@"%.0f B/s", bytesPerSec];
    if (bytesPerSec < 1024.0 * 1024.0) return [NSString stringWithFormat:@"%.1f KB/s", bytesPerSec / 1024.0];
    return [NSString stringWithFormat:@"%.2f MB/s", bytesPerSec / (1024.0 * 1024.0)];
}

NSString *TRFormatETA(NSTimeInterval seconds)
{
    if (seconds < 0 || seconds > 86400 * 365 || isnan(seconds)) return @"--";
    NSInteger s = (NSInteger)seconds;
    if (s < 60) return [NSString stringWithFormat:@"%lds", (long)s];
    if (s < 3600) return [NSString stringWithFormat:@"%ldm %lds", (long)(s / 60), (long)(s % 60)];
    if (s < 86400) return [NSString stringWithFormat:@"%ldh %ldm", (long)(s / 3600), (long)((s % 3600) / 60)];
    return [NSString stringWithFormat:@"%ldd %ldh", (long)(s / 86400), (long)((s % 86400) / 3600)];
}

NSString *TRFormatRatio(double ratio)
{
    if (isnan(ratio) || ratio < 0) return @"0.00";
    return [NSString stringWithFormat:@"%.2f", ratio];
}

NSString *TRHexString(NSData *data)
{
    if (!data.length) return @"";
    const unsigned char *b = data.bytes;
    NSMutableString *hex = [NSMutableString stringWithCapacity:data.length * 2];
    for (NSUInteger i = 0; i < data.length; i++) {
        [hex appendFormat:@"%02x", b[i]];
    }
    return [hex copy];
}

NSData *TRDataFromHex(NSString *hex)
{
    if (!hex.length) return [NSData data];
    NSMutableData *data = [NSMutableData dataWithCapacity:hex.length / 2];
    char byteChars[3] = {'\0', '\0', '\0'};
    for (NSUInteger i = 0; i + 1 < hex.length; i += 2) {
        byteChars[0] = (char)[hex characterAtIndex:i];
        byteChars[1] = (char)[hex characterAtIndex:i + 1];
        unsigned long wholeByte = strtoul(byteChars, NULL, 16);
        unsigned char byte = (unsigned char)wholeByte;
        [data appendBytes:&byte length:1];
    }
    return [data copy];
}

NSData *TRSHA1(NSData *data)
{
    if (!data) return nil;
    unsigned char digest[CC_SHA1_DIGEST_LENGTH];
    CC_SHA1(data.bytes, (CC_LONG)data.length, digest);
    return [NSData dataWithBytes:digest length:CC_SHA1_DIGEST_LENGTH];
}

void TRSHA1Raw(const void *bytes, size_t length, unsigned char out20[20])
{
    CC_SHA1(bytes, (CC_LONG)length, out20);
}

NSString *TRPeerIdGenerate(void)
{
    // Client identifier standard: -TR0100- followed by 12 random characters
    // TR = Torrenter, 0100 = 0.1.0
    NSMutableString *str = [NSMutableString stringWithString:@"-TR0100-"];
    const char charset[] = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz";
    for (int i = 0; i < 12; i++) {
        uint32_t r = arc4random_uniform((uint32_t)(sizeof(charset) - 1));
        [str appendFormat:@"%c", charset[r]];
    }
    return [str copy];
}
