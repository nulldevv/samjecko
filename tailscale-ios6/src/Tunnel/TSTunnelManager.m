#pragma clang diagnostic ignored "-Wunguarded-availability"
#import "TSTunnelManager.h"
#import "TSUTunDevice.h"
#import "TSWireGuardTunnel.h"
#import "TSWireGuardCrypto.h"
#import "TSClient.h"
#import "TSAccount.h"
#import "TSCommon.h"
#import <Security/Security.h>
#include <spawn.h>
#include <sys/wait.h>

extern char **environ;

NSString * const TSTunnelStateDidChangeNotification = @"TSTunnelStateDidChangeNotification";
NSString * const TSTunnelStatsDidUpdateNotification = @"TSTunnelStatsDidUpdateNotification";

static NSString * const kTSPrivateKeyAccount = @"ts_wg_private_key";
static NSString * const kTSKeychainService = @"com.ios6.tailscale";

@interface TSTunnelManager () {
    uint8_t _privateKey[32];
    uint8_t _publicKey[32];
}
@property (nonatomic) TSTunnelState state;
@property (nonatomic, copy) NSString *statusMessage;
@property (nonatomic, copy) NSString *assignedIP;
@property (nonatomic, strong) TSUTunDevice *utun;
@property (nonatomic, strong) TSWireGuardTunnel *tunnel;
@property (nonatomic, strong) NSTimer *statsTimer;
@end

@implementation TSTunnelManager

+ (instancetype)shared
{
    static TSTunnelManager *shared;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        shared = [[TSTunnelManager alloc] init];
    });
    return shared;
}

- (instancetype)init
{
    self = [super init];
    if (self) {
        _state = TSTunnelStateDisconnected;
        _statusMessage = L(@"Disconnected");
        _utun = [[TSUTunDevice alloc] init];
        _tunnel = [[TSWireGuardTunnel alloc] init];
        [self loadOrGenerateKeys];
    }
    return self;
}

- (void)loadOrGenerateKeys
{
    // Try to load existing private key from Keychain
    NSDictionary *query = @{
        (__bridge id)kSecClass: (__bridge id)kSecClassGenericPassword,
        (__bridge id)kSecAttrService: kTSKeychainService,
        (__bridge id)kSecAttrAccount: kTSPrivateKeyAccount,
        (__bridge id)kSecReturnData: (id)kCFBooleanTrue,
        (__bridge id)kSecMatchLimit: (__bridge id)kSecMatchLimitOne
    };
    CFTypeRef result = NULL;
    OSStatus st = SecItemCopyMatching((__bridge CFDictionaryRef)query, &result);
    if (st == errSecSuccess && result) {
        NSData *data = (__bridge_transfer NSData *)result;
        if (data.length == 32) {
            memcpy(_privateKey, data.bytes, 32);
            static const uint8_t basepoint[32] = {9};
            ts_curve25519_shared_secret(_publicKey, _privateKey, basepoint);
            return;
        }
    }

    // Generate fresh Curve25519 keypair
    ts_curve25519_generate_keypair(_publicKey, _privateKey);

    // Save to Keychain
    NSData *data = [NSData dataWithBytes:_privateKey length:32];
    NSDictionary *addQuery = @{
        (__bridge id)kSecClass: (__bridge id)kSecClassGenericPassword,
        (__bridge id)kSecAttrService: kTSKeychainService,
        (__bridge id)kSecAttrAccount: kTSPrivateKeyAccount,
        (__bridge id)kSecValueData: data
    };
    SecItemDelete((__bridge CFDictionaryRef)addQuery);
    SecItemAdd((__bridge CFDictionaryRef)addQuery, NULL);
}

- (NSString *)publicKeyBase64
{
    char b64[45];
    ts_key_to_base64(b64, _publicKey);
    return [NSString stringWithUTF8String:b64];
}

- (NSString *)interfaceName
{
    return self.utun.interfaceName;
}

- (unsigned long long)bytesIn { return self.tunnel.bytesReceived; }
- (unsigned long long)bytesOut { return self.tunnel.bytesSent; }
- (uint32_t)packetsIn { return self.tunnel.packetsReceived; }
- (uint32_t)packetsOut { return self.tunnel.packetsSent; }

- (void)setVPNStatusBarIndicatorVisible:(BOOL)visible
{
    UIApplication *app = [UIApplication sharedApplication];
    SEL addSel = NSSelectorFromString(@"addStatusBarStyleOverrides:");
    SEL rmSel  = NSSelectorFromString(@"removeStatusBarStyleOverrides:");

    typedef void (*TSStatusOverrideFunc)(id, SEL, int);

    if (visible && [app respondsToSelector:addSel]) {
        TSStatusOverrideFunc func = (TSStatusOverrideFunc)[app methodForSelector:addSel];
        if (func) func(app, addSel, 1);
    } else if (!visible && [app respondsToSelector:rmSel]) {
        TSStatusOverrideFunc func = (TSStatusOverrideFunc)[app methodForSelector:rmSel];
        if (func) func(app, rmSel, 1);
    }
}

- (void)connectWithCompletion:(void (^)(BOOL success, NSError *error))completion
{
    // The experimental implementation below has no interoperable control-plane
    // registration or WireGuard handshake. Never install routes or claim a VPN.
    NSError *error = TSMakeError(TSErrorUnsupported, L(@"This build can list your devices, but it cannot establish a Tailscale or Headscale VPN tunnel. No network routes were changed. Use a supported VPN client to reach private addresses."));
    self.state = TSTunnelStateError;
    self.assignedIP = nil;
    self.statusMessage = error.localizedDescription;
    [[NSNotificationCenter defaultCenter] postNotificationName:TSTunnelStateDidChangeNotification object:self];
    if (completion) completion(NO, error);
}

#if 0
// Historical experiment retained for redevelopment only. Do not enable without
// real enrollment, authenticated session negotiation and interoperability tests.
- (void)connectWithCompletion:(void (^)(BOOL success, NSError *error))completion
{
    if (self.state == TSTunnelStateConnected || self.state == TSTunnelStateConnecting) {
        if (completion) completion(YES, nil);
        return;
    }

    self.state = TSTunnelStateConnecting;
    self.statusMessage = L(@"Connecting to Tailnet…");
    [[NSNotificationCenter defaultCenter] postNotificationName:TSTunnelStateDidChangeNotification object:self];

    TSAccount *acc = [TSAccount sharedAccount];
    TSClient *client = [TSClient sharedClient];

    __weak typeof(self) weakSelf = self;
    [client fetchNodesWithCompletion:^(NSArray *nodes, NSError *error) {
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (!strongSelf) return;

        if (error && !nodes.count) {
            strongSelf.state = TSTunnelStateError;
            strongSelf.statusMessage = [NSString stringWithFormat:L(@"Connection error: %@"), error.localizedDescription];
            [[NSNotificationCenter defaultCenter] postNotificationName:TSTunnelStateDidChangeNotification object:strongSelf];
            if (completion) completion(NO, error);
            return;
        }

        // Determine this device's Tailscale IP
        NSString *deviceIP = @"100.120.30.99";
        for (TSNode *n in nodes) {
            if ([n.os.lowercaseString isEqualToString:@"ios"] && n.primaryIPv4.length) {
                deviceIP = n.primaryIPv4;
                break;
            }
        }
        strongSelf.assignedIP = deviceIP;

        // Open kernel utun0 interface
        NSError *utunErr = nil;
        if (![strongSelf.utun openTunnelWithIP:deviceIP error:&utunErr]) {
            strongSelf.state = TSTunnelStateError;
            strongSelf.statusMessage = [NSString stringWithFormat:L(@"utun error: %@"), utunErr.localizedDescription];
            [[NSNotificationCenter defaultCenter] postNotificationName:TSTunnelStateDidChangeNotification object:strongSelf];
            if (completion) completion(NO, utunErr);
            return;
        }

        // Build WireGuard peer list from Tailnet nodes
        NSMutableArray *wgPeers = [NSMutableArray array];
        BOOL isExitActive = NO;
        for (TSNode *node in nodes) {
            if ([node.primaryIPv4 isEqualToString:deviceIP]) continue;

            TSWireGuardPeer *p = [[TSWireGuardPeer alloc] init];
            p.name = node.hostname;
            p.publicKeyBase64 = node.nodeKey.length ? node.nodeKey : [strongSelf publicKeyBase64];
            p.endpointHost = [node directEndpointHost] ?: node.primaryIPv4;
            p.endpointPort = [node directEndpointPort];

            NSMutableArray *allowed = [NSMutableArray array];
            if (node.primaryIPv4) [allowed addObject:[NSString stringWithFormat:@"%@/32", node.primaryIPv4]];

            if ([acc.selectedExitNodeId isEqualToString:node.nodeId]) {
                [allowed addObject:@"0.0.0.0/0"];
                isExitActive = YES;
            }
            p.allowedIPs = allowed;
            [wgPeers addObject:p];
        }

        // Configure system routing
        [strongSelf.utun setRoutesForSubnets:nil isExitNode:isExitActive error:nil];

        // Start WireGuard tunnel thread
        NSError *wgErr = nil;
        if (![strongSelf.tunnel startWithUTun:strongSelf.utun privateKey:strongSelf->_privateKey peers:wgPeers error:&wgErr]) {
            [strongSelf.utun teardown];
            strongSelf.state = TSTunnelStateError;
            strongSelf.statusMessage = [NSString stringWithFormat:L(@"WireGuard error: %@"), wgErr.localizedDescription];
            [[NSNotificationCenter defaultCenter] postNotificationName:TSTunnelStateDidChangeNotification object:strongSelf];
            if (completion) completion(NO, wgErr);
            return;
        }

        // Successfully connected!
        strongSelf.state = TSTunnelStateConnected;
        strongSelf.statusMessage = [NSString stringWithFormat:L(@"Connected (%@)"), strongSelf.utun.interfaceName];
        [strongSelf setVPNStatusBarIndicatorVisible:YES];
        [strongSelf startStatsTimer];
        [strongSelf setupLANProxiesForNodes:nodes];

        [[NSNotificationCenter defaultCenter] postNotificationName:TSTunnelStateDidChangeNotification object:strongSelf];
        if (completion) completion(YES, nil);
    }];
}

#endif

- (void)setupLANProxiesForNodes:(NSArray *)nodes
{
    NSString *helper = [self.utun helperPath];
    const char *helperCStr = [helper UTF8String];

    for (TSNode *node in nodes) {
        NSString *direct = [node directEndpointHost];
        if (direct.length && ![node.primaryIPv4 isEqualToString:self.assignedIP]) {
            if ([direct hasPrefix:@"192.168."] || [direct hasPrefix:@"10."] || [direct hasPrefix:@"172."]) {
                const char *tsIP = [node.primaryIPv4 UTF8String];
                const char *lanIP = [direct UTF8String];
                if (tsIP && lanIP) {
                    char * const argv[] = { (char *)"tstunhelper", (char *)"proxy", (char *)tsIP, (char *)lanIP, NULL };
                    pid_t pid = 0;
                    if (posix_spawn(&pid, helperCStr, NULL, NULL, argv, environ) == 0) {
                        int status = 0;
                        waitpid(pid, &status, 0);
                        TSLog(@"Configured LAN peer proxy for %@ -> %@", node.primaryIPv4, direct);
                    }
                }
            }
        }
    }
}

static void TSKillRunningProxies(void)
{
    pid_t pid = 0;
    char * const argv[] = { (char *)"killall", (char *)"tstunhelper", NULL };
    if (posix_spawn(&pid, "/usr/bin/killall", NULL, NULL, argv, environ) == 0) {
        int st = 0;
        waitpid(pid, &st, 0);
    }
}

- (void)disconnect
{
    [self.statsTimer invalidate];
    self.statsTimer = nil;

    [self.tunnel stop];
    [self.utun teardown];
    [self setVPNStatusBarIndicatorVisible:NO];
    TSKillRunningProxies();

    self.state = TSTunnelStateDisconnected;
    self.statusMessage = L(@"Disconnected");
    [[NSNotificationCenter defaultCenter] postNotificationName:TSTunnelStateDidChangeNotification object:self];
}

- (void)startStatsTimer
{
    [self.statsTimer invalidate];
    self.statsTimer = [NSTimer scheduledTimerWithTimeInterval:1.5 target:self selector:@selector(onStatsTick) userInfo:nil repeats:YES];
}

- (void)onStatsTick
{
    if (self.state == TSTunnelStateConnected) {
        [[NSNotificationCenter defaultCenter] postNotificationName:TSTunnelStatsDidUpdateNotification object:self];
    }
}

@end
