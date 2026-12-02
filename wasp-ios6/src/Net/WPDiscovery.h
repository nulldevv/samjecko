// WPDiscovery.h - Automatic discovery of MusicBee Remote servers on local Wi-Fi.
#import <Foundation/Foundation.h>
#import "WPServerInfo.h"

@interface WPDiscovery : NSObject <NSNetServiceBrowserDelegate, NSNetServiceDelegate>

+ (instancetype)sharedDiscovery;

@property (nonatomic, readonly) NSArray *discoveredServers; // Array of WPServerInfo
@property (nonatomic, readonly) BOOL isSearching;

- (void)startDiscovery;
- (void)stopDiscovery;

@end
