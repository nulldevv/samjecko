// WPDiscovery.m - Automatic discovery of MusicBee Remote servers on local Wi-Fi.
#import "WPDiscovery.h"
#import "WPCommon.h"
#import <arpa/inet.h>
#import <netinet/in.h>
#import <sys/socket.h>

@interface WPDiscovery () {
    NSNetServiceBrowser *_browser;
    NSMutableArray *_resolvingServices;
    NSMutableArray *_servers;
    int _udpSocket;
    CFSocketRef _cfUdpSocket;
    CFRunLoopSourceRef _udpSource;
    NSTimer *_udpProbeTimer;
}

@property (nonatomic, readwrite) NSArray *discoveredServers;
@property (nonatomic, readwrite) BOOL isSearching;

@end

@implementation WPDiscovery

+ (instancetype)sharedDiscovery
{
    static WPDiscovery *sShared = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        sShared = [[WPDiscovery alloc] init];
    });
    return sShared;
}

- (instancetype)init
{
    self = [super init];
    if (self) {
        _udpSocket = -1;
        _servers = [NSMutableArray array];
        _resolvingServices = [NSMutableArray array];
        _discoveredServers = @[];
    }
    return self;
}

- (void)startDiscovery
{
    if (self.isSearching) return;
    self.isSearching = YES;

    [_servers removeAllObjects];
    self.discoveredServers = @[];
    [[NSNotificationCenter defaultCenter] postNotificationName:WPDiscoveredServersDidChangeNotification object:self];

    WPLog(@"Starting Bonjour discovery for _mbrc._tcp...");
    _browser = [[NSNetServiceBrowser alloc] init];
    _browser.delegate = self;
    [_browser searchForServicesOfType:@"_mbrc._tcp." inDomain:@""];

    [self startUdpBroadcastProbe];
}

- (void)stopDiscovery
{
    if (!self.isSearching) return;
    self.isSearching = NO;

    [_browser stop];
    _browser.delegate = nil;
    _browser = nil;

    for (NSNetService *service in _resolvingServices) {
        [service stop];
        service.delegate = nil;
    }
    [_resolvingServices removeAllObjects];

    [self stopUdpBroadcastProbe];
    WPLog(@"Discovery stopped");
}

#pragma mark - NSNetServiceBrowserDelegate

- (void)netServiceBrowser:(NSNetServiceBrowser *)aNetServiceBrowser didFindService:(NSNetService *)aNetService moreComing:(BOOL)moreComing
{
    WPLog(@"Found Bonjour service: %@", aNetService.name);
    aNetService.delegate = self;
    [_resolvingServices addObject:aNetService];
    [aNetService resolveWithTimeout:5.0];
}

- (void)netServiceBrowser:(NSNetServiceBrowser *)aNetServiceBrowser didRemoveService:(NSNetService *)aNetService moreComing:(BOOL)moreComing
{
    WPLog(@"Removed service: %@", aNetService.name);
    for (WPServerInfo *info in [_servers copy]) {
        if ([info.name isEqualToString:aNetService.name]) {
            [_servers removeObject:info];
        }
    }
    self.discoveredServers = [_servers copy];
    [[NSNotificationCenter defaultCenter] postNotificationName:WPDiscoveredServersDidChangeNotification object:self];
}

#pragma mark - NSNetServiceDelegate

- (void)netServiceDidResolveAddress:(NSNetService *)sender
{
    WPLog(@"Resolved service: %@ (port %ld)", sender.name, (long)sender.port);

    NSString *ipStr = nil;
    for (NSData *addrData in sender.addresses) {
        struct sockaddr *sa = (struct sockaddr *)[addrData bytes];
        if (addrData.length >= sizeof(struct sockaddr_in) && sa->sa_family == AF_INET) {
            struct sockaddr_in *sin = (struct sockaddr_in *)sa;
            char ip[INET_ADDRSTRLEN];
            inet_ntop(AF_INET, &(sin->sin_addr), ip, INET_ADDRSTRLEN);
            ipStr = [NSString stringWithUTF8String:ip];
            break;
        }
    }

    if (ipStr && [ipStr length] > 0) {
        WPServerInfo *info = [WPServerInfo serverWithName:sender.name host:ipStr port:sender.port];
        if (![_servers containsObject:info]) {
            [_servers addObject:info];
            self.discoveredServers = [_servers copy];
            [[NSNotificationCenter defaultCenter] postNotificationName:WPDiscoveredServersDidChangeNotification object:self];
        }
    }

    sender.delegate = nil;
    [_resolvingServices removeObject:sender];
}

- (void)netService:(NSNetService *)sender didNotResolve:(NSDictionary *)errorDict
{
    WPLog(@"Failed to resolve %@: %@", sender.name, errorDict);
    sender.delegate = nil;
    [_resolvingServices removeObject:sender];
}

#pragma mark - UDP Discovery Fallback

- (void)startUdpBroadcastProbe
{
    _udpSocket = socket(AF_INET, SOCK_DGRAM, 0);
    if (_udpSocket < 0) return;

    int broadcast = 1;
    setsockopt(_udpSocket, SOL_SOCKET, SO_BROADCAST, &broadcast, sizeof(broadcast));

    int reuse = 1;
    setsockopt(_udpSocket, SOL_SOCKET, SO_REUSEADDR, &reuse, sizeof(reuse));

    struct sockaddr_in bindAddr;
    memset(&bindAddr, 0, sizeof(bindAddr));
    bindAddr.sin_family = AF_INET;
    bindAddr.sin_port = htons(0); // Any free port
    bindAddr.sin_addr.s_addr = htonl(INADDR_ANY);
    bind(_udpSocket, (struct sockaddr *)&bindAddr, sizeof(bindAddr));

    CFSocketContext ctx = {0, (__bridge void *)self, NULL, NULL, NULL};
    _cfUdpSocket = CFSocketCreateWithNative(kCFAllocatorDefault, _udpSocket, kCFSocketReadCallBack, UdpReadCallback, &ctx);
    if (_cfUdpSocket) {
        _udpSource = CFSocketCreateRunLoopSource(kCFAllocatorDefault, _cfUdpSocket, 0);
        CFRunLoopAddSource(CFRunLoopGetCurrent(), _udpSource, kCFRunLoopCommonModes);
    }

    // Send probe immediately, then every 3 seconds
    [self sendUdpProbe];
    _udpProbeTimer = [NSTimer scheduledTimerWithTimeInterval:3.0
                                                      target:self
                                                    selector:@selector(sendUdpProbe)
                                                    userInfo:nil
                                                     repeats:YES];
}

- (void)stopUdpBroadcastProbe
{
    [_udpProbeTimer invalidate];
    _udpProbeTimer = nil;

    if (_udpSource) {
        CFRunLoopRemoveSource(CFRunLoopGetCurrent(), _udpSource, kCFRunLoopCommonModes);
        CFRelease(_udpSource);
        _udpSource = NULL;
    }
    if (_cfUdpSocket) {
        CFSocketInvalidate(_cfUdpSocket);
        CFRelease(_cfUdpSocket);
        _cfUdpSocket = NULL;
        _udpSocket = -1; // CFSocketInvalidate closes its native descriptor.
    }
    if (_udpSocket >= 0) {
        close(_udpSocket);
        _udpSocket = -1;
    }
}

- (void)sendUdpProbe
{
    if (_udpSocket < 0) return;

    NSDictionary *probeDict = @{
        @"context": @"discovery",
        @"data": @{ @"protocol": @YES, @"client": @"Wasp" }
    };
    NSData *probeData = [NSJSONSerialization dataWithJSONObject:probeDict options:0 error:nil];
    if (!probeData) return;

    struct sockaddr_in bcastAddr;
    memset(&bcastAddr, 0, sizeof(bcastAddr));
    bcastAddr.sin_family = AF_INET;
    bcastAddr.sin_port = htons(3000); // Standard MBRC port
    bcastAddr.sin_addr.s_addr = htonl(INADDR_BROADCAST);

    sendto(_udpSocket, [probeData bytes], [probeData length], 0, (struct sockaddr *)&bcastAddr, sizeof(bcastAddr));
}

static void UdpReadCallback(CFSocketRef s, CFSocketCallBackType type, CFDataRef address, const void *data, void *info)
{
    WPDiscovery *disc = (__bridge WPDiscovery *)info;
    [disc handleUdpRead];
}

- (void)handleUdpRead
{
    char buf[2048];
    struct sockaddr_in senderAddr;
    socklen_t addrLen = sizeof(senderAddr);
    ssize_t len = recvfrom(_udpSocket, buf, sizeof(buf) - 1, 0, (struct sockaddr *)&senderAddr, &addrLen);
    if (len <= 0) return;

    buf[len] = '\0';
    NSData *data = [NSData dataWithBytes:buf length:len];
    id json = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
    if ([json isKindOfClass:[NSDictionary class]]) {
        char ip[INET_ADDRSTRLEN];
        inet_ntop(AF_INET, &(senderAddr.sin_addr), ip, INET_ADDRSTRLEN);
        NSString *ipStr = [NSString stringWithUTF8String:ip];

        NSDictionary *nested = [json[@"data"] isKindOfClass:[NSDictionary class]] ? json[@"data"] : nil;
        id nameValue = json[@"name"] ?: nested[@"name"];
        NSString *serverName = [nameValue isKindOfClass:[NSString class]] ? nameValue : [NSString stringWithFormat:@"MusicBee (%@)", ipStr];
        id portValue = json[@"port"] ?: nested[@"port"];
        NSInteger port = [portValue respondsToSelector:@selector(integerValue)] ? [portValue integerValue] : 3000;
        if (port <= 0 || port > 65535) port = 3000;

        WPServerInfo *info = [WPServerInfo serverWithName:serverName host:ipStr port:port];
        if (![_servers containsObject:info]) {
            [_servers addObject:info];
            self.discoveredServers = [_servers copy];
            [[NSNotificationCenter defaultCenter] postNotificationName:WPDiscoveredServersDidChangeNotification object:self];
        }
    }
}

@end
