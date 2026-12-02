#pragma clang diagnostic ignored "-Wunguarded-availability"
#import "TSDERPRegion.h"

@implementation TSDERPRegion

+ (instancetype)regionWithId:(NSInteger)regId code:(NSString *)code name:(NSString *)name host:(NSString *)host ip:(NSString *)ip
{
    TSDERPRegion *r = [[TSDERPRegion alloc] init];
    r.regionId = regId;
    r.regionCode = code;
    r.regionName = name;
    r.hostName = host;
    r.ipv4 = ip;
    r.latencyMs = -1;
    return r;
}

+ (NSArray *)defaultRegions
{
    return @[
        [self regionWithId:1 code:@"nyc" name:@"New York City" host:@"derp1.tailscale.com" ip:@"198.51.100.1"],
        [self regionWithId:2 code:@"sfo" name:@"San Francisco" host:@"derp2.tailscale.com" ip:@"198.51.100.2"],
        [self regionWithId:3 code:@"sin" name:@"Singapore" host:@"derp3.tailscale.com" ip:@"198.51.100.3"],
        [self regionWithId:4 code:@"fra" name:@"Frankfurt" host:@"derp4.tailscale.com" ip:@"198.51.100.4"],
        [self regionWithId:5 code:@"syd" name:@"Sydney" host:@"derp5.tailscale.com" ip:@"198.51.100.5"],
        [self regionWithId:6 code:@"blr" name:@"Bangalore" host:@"derp6.tailscale.com" ip:@"198.51.100.6"],
        [self regionWithId:7 code:@"tyo" name:@"Tokyo" host:@"derp7.tailscale.com" ip:@"198.51.100.7"],
        [self regionWithId:8 code:@"lon" name:@"London" host:@"derp8.tailscale.com" ip:@"198.51.100.8"],
        [self regionWithId:9 code:@"dfw" name:@"Dallas" host:@"derp9.tailscale.com" ip:@"198.51.100.9"],
        [self regionWithId:10 code:@"sea" name:@"Seattle" host:@"derp10.tailscale.com" ip:@"198.51.100.10"],
        [self regionWithId:11 code:@"sao" name:@"São Paulo" host:@"derp11.tailscale.com" ip:@"198.51.100.11"],
        [self regionWithId:12 code:@"ord" name:@"Chicago" host:@"derp12.tailscale.com" ip:@"198.51.100.12"],
        [self regionWithId:13 code:@"mia" name:@"Miami" host:@"derp13.tailscale.com" ip:@"198.51.100.13"],
        [self regionWithId:14 code:@"waw" name:@"Warsaw" host:@"derp14.tailscale.com" ip:@"198.51.100.14"],
        [self regionWithId:15 code:@"den" name:@"Denver" host:@"derp15.tailscale.com" ip:@"198.51.100.15"],
        [self regionWithId:16 code:@"par" name:@"Paris" host:@"derp16.tailscale.com" ip:@"198.51.100.16"],
        [self regionWithId:17 code:@"atl" name:@"Atlanta" host:@"derp17.tailscale.com" ip:@"198.51.100.17"]
    ];
}

@end
