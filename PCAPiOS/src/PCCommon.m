#import "PCCommon.h"
#include <sys/stat.h>
#include <ifaddrs.h>
#include <arpa/inet.h>
#include <net/if.h>

NSString * const PCErrorDomain = @"com.ios6.pcapios.error";
NSString * const PCCaptureStoreDidChangeNotification = @"PCCaptureStoreDidChangeNotification";
NSString * const PCCaptureStateDidChangeNotification = @"PCCaptureStateDidChangeNotification";
NSString * const PCSettingsDidChangeNotification = @"PCSettingsDidChangeNotification";
NSString * const PCOpenRequestInComposerNotification = @"PCOpenRequestInComposerNotification";

NSError *PCMakeError(NSInteger code, NSString *message)
{
    return [NSError errorWithDomain:PCErrorDomain
                               code:code
                           userInfo:@{ NSLocalizedDescriptionKey: message ?: @"Error" }];
}

NSString *PCStr(id value)
{
    if ([value isKindOfClass:[NSString class]]) return (NSString *)value;
    if ([value isKindOfClass:[NSNumber class]]) return [(NSNumber *)value stringValue];
    return nil;
}

NSDictionary *PCDict(id value)
{
    return [value isKindOfClass:[NSDictionary class]] ? (NSDictionary *)value : nil;
}

NSArray *PCArr(id value)
{
    return [value isKindOfClass:[NSArray class]] ? (NSArray *)value : nil;
}

NSInteger PCInt(id value)
{
    if ([value respondsToSelector:@selector(integerValue)]) return [value integerValue];
    return 0;
}

BOOL PCBool(id value)
{
    if ([value respondsToSelector:@selector(boolValue)]) return [value boolValue];
    return NO;
}

NSString *PCSpoolDirectory(void)
{
    NSString *dir = @"/var/tmp/pcapios";
    mkdir("/var/tmp/pcapios", 01777);
    chmod("/var/tmp/pcapios", 01777);
    if ([[NSFileManager defaultManager] isWritableFileAtPath:dir]) {
        return dir;
    }
    NSArray *paths = NSSearchPathForDirectoriesInDomains(NSCachesDirectory, NSUserDomainMask, YES);
    NSString *fallback = [[paths firstObject] stringByAppendingPathComponent:@"pcapios"];
    [[NSFileManager defaultManager] createDirectoryAtPath:fallback withIntermediateDirectories:YES attributes:nil error:NULL];
    return fallback;
}

NSString *PCSpoolEventsFilePath(void)
{
    return [PCSpoolDirectory() stringByAppendingPathComponent:@"events.jsonl"];
}

NSString *PCSpoolConfigFilePath(void)
{
    return [PCSpoolDirectory() stringByAppendingPathComponent:@"config.plist"];
}

NSString *PCFormatBytes(long long bytes)
{
    if (bytes < 1024) return [NSString stringWithFormat:@"%lld B", bytes];
    if (bytes < 1024 * 1024) return [NSString stringWithFormat:@"%.1f KB", (double)bytes / 1024.0];
    return [NSString stringWithFormat:@"%.2f MB", (double)bytes / (1024.0 * 1024.0)];
}

NSString *PCDeviceLANAddress(void)
{
    NSString *address = @"127.0.0.1";
    struct ifaddrs *interfaces = NULL;
    if (getifaddrs(&interfaces) == 0) {
        for (struct ifaddrs *temp = interfaces; temp != NULL; temp = temp->ifa_next) {
            if (!temp->ifa_addr || temp->ifa_addr->sa_family != AF_INET) continue;
            if (!(temp->ifa_flags & IFF_UP) || (temp->ifa_flags & IFF_LOOPBACK)) continue;
            NSString *name = [NSString stringWithUTF8String:temp->ifa_name];
            if ([name hasPrefix:@"en"] || [name hasPrefix:@"pdp_ip"] || [name hasPrefix:@"bridge"]) {
                char buf[INET_ADDRSTRLEN];
                const struct sockaddr_in *addr = (const struct sockaddr_in *)temp->ifa_addr;
                if (inet_ntop(AF_INET, &addr->sin_addr, buf, sizeof(buf))) {
                    address = [NSString stringWithUTF8String:buf];
                    if ([name isEqualToString:@"en0"]) break;
                }
            }
        }
        freeifaddrs(interfaces);
    }
    return address;
}
