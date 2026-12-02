#pragma clang diagnostic ignored "-Wunguarded-availability"
#import "TSWireGuardTunnel.h"
#import "TSWireGuardCrypto.h"
#import "TSCommon.h"

#include <sys/types.h>
#include <sys/socket.h>
#include <netinet/in.h>
#include <arpa/inet.h>
#include <netdb.h>
#include <fcntl.h>
#include <unistd.h>
#include <errno.h>

@implementation TSWireGuardPeer
@end

@interface TSWireGuardTunnel ()
@property (nonatomic) BOOL isRunning;
@property (nonatomic) unsigned long long bytesSent;
@property (nonatomic) unsigned long long bytesReceived;
@property (nonatomic) uint32_t packetsSent;
@property (nonatomic) uint32_t packetsReceived;
@property (nonatomic, strong) TSUTunDevice *utun;
@property (nonatomic, strong) NSArray *peers;
@property (nonatomic) int udpSocket;

@end

@implementation TSWireGuardTunnel {
    dispatch_queue_t _txQueue;
    dispatch_queue_t _rxQueue;
    BOOL _shouldStop;
    uint8_t _privateKey[32];
}

- (instancetype)init
{
    self = [super init];
    if (self) {
        _udpSocket = -1;
        _txQueue = dispatch_queue_create("com.ios6.tailscale.wg.tx", DISPATCH_QUEUE_SERIAL);
        _rxQueue = dispatch_queue_create("com.ios6.tailscale.wg.rx", DISPATCH_QUEUE_SERIAL);
    }
    return self;
}

- (void)dealloc
{
    [self stop];
}

- (BOOL)startWithUTun:(TSUTunDevice *)utun
           privateKey:(const uint8_t *)privateKey
                peers:(NSArray *)peers
                error:(NSError **)error
{
    [self stop];

    self.utun = utun;
    memcpy(_privateKey, privateKey, 32);
    self.peers = peers;
    self.bytesSent = 0;
    self.bytesReceived = 0;
    self.packetsSent = 0;
    self.packetsReceived = 0;
    _shouldStop = NO;

    // Derive WireGuard shared secret for all peers
    for (TSWireGuardPeer *p in peers) {
        uint8_t peerPubKey[32];
        if (ts_base64_to_key(peerPubKey, p.publicKeyBase64.UTF8String)) {
            p.hasSharedKey = ts_curve25519_shared_secret(p->sharedKey, _privateKey, peerPubKey);
        }
    }

    // Bind UDP socket
    int sock = socket(AF_INET, SOCK_DGRAM, IPPROTO_UDP);
    if (sock < 0) {
        if (error) *error = TSMakeError(errno, @"Failed to open UDP socket");
        return NO;
    }

    struct sockaddr_in sin;
    memset(&sin, 0, sizeof(sin));
    sin.sin_len = sizeof(sin);
    sin.sin_family = AF_INET;
    sin.sin_port = htons(41641); // Tailscale default UDP port
    sin.sin_addr.s_addr = htonl(INADDR_ANY);

    if (bind(sock, (struct sockaddr *)&sin, sizeof(sin)) < 0) {
        // Fallback to ephemeral port
        sin.sin_port = htons(0);
        bind(sock, (struct sockaddr *)&sin, sizeof(sin));
    }

    int flags = fcntl(sock, F_GETFL, 0);
    fcntl(sock, F_SETFL, flags | O_NONBLOCK);

    self.udpSocket = sock;
    self.isRunning = YES;

    TSLog(@"WireGuard tunnel started on UDP port: %d", ntohs(sin.sin_port));

    // Spawn Tx loop (utun -> wireguard UDP)
    dispatch_async(_txQueue, ^{
        [self runTxLoop];
    });

    // Spawn Rx loop (wireguard UDP -> utun)
    dispatch_async(_rxQueue, ^{
        [self runRxLoop];
    });

    return YES;
}

- (TSWireGuardPeer *)findPeerForDestinationIPv4:(uint32_t)destIP
{
    char ipStr[INET_ADDRSTRLEN];
    struct in_addr in;
    in.s_addr = destIP;
    inet_ntop(AF_INET, &in, ipStr, sizeof(ipStr));
    NSString *destStr = [NSString stringWithUTF8String:ipStr];

    for (TSWireGuardPeer *p in self.peers) {
        for (NSString *allowed in p.allowedIPs) {
            if ([allowed isEqualToString:@"0.0.0.0/0"] || [allowed isEqualToString:destStr] ||
                [destStr hasPrefix:[allowed stringByReplacingOccurrencesOfString:@"/32" withString:@""]]) {
                return p;
            }
        }
    }
    return self.peers.firstObject;
}

- (void)runTxLoop
{
    uint8_t ipPacket[1600];
    uint8_t wgPacket[1600 + 32];

    while (!_shouldStop && self.isRunning && self.utun.isUp) {
        ssize_t n = [self.utun readIPPacket:ipPacket maxLength:sizeof(ipPacket)];
        if (n <= 0) {
            usleep(2000); // 2ms backoff
            continue;
        }

        // Parse IPv4 destination
        if (n >= 20 && (ipPacket[0] >> 4) == 4) {
            uint32_t destIP = *(uint32_t *)(ipPacket + 16);
            TSWireGuardPeer *peer = [self findPeerForDestinationIPv4:destIP];

            if (peer && peer.hasSharedKey && peer.endpointHost.length) {
                // WireGuard Data packet (Type 4)
                wgPacket[0] = 4; // Type 4
                wgPacket[1] = 0; wgPacket[2] = 0; wgPacket[3] = 0;
                uint64_t counter = peer.txCounter++;
                memcpy(wgPacket + 4, &counter, 8);

                uint8_t tag[TS_TAG_LEN];
                ts_chacha20_poly1305_encrypt(wgPacket + 12, tag, ipPacket, n, NULL, 0, counter, peer->sharedKey);
                memcpy(wgPacket + 12 + n, tag, TS_TAG_LEN);
                size_t wgTotal = 12 + n + TS_TAG_LEN;

                // Send via UDP only if outer endpoint is NOT inside 100.64.0.0/10 CGNAT
                // (prevents routing loop back into utun0 when endpoint is synthetic)
                struct sockaddr_in to;
                memset(&to, 0, sizeof(to));
                to.sin_len = sizeof(to);
                to.sin_family = AF_INET;
                to.sin_port = htons(peer.endpointPort ? peer.endpointPort : 41641);
                if (inet_pton(AF_INET, peer.endpointHost.UTF8String, &to.sin_addr) == 1) {
                    uint32_t hostOrder = ntohl(to.sin_addr.s_addr);
                    if ((hostOrder & 0xFFC00000) != 0x64400000) {
                        sendto(self.udpSocket, wgPacket, wgTotal, 0, (struct sockaddr *)&to, sizeof(to));
                    }
                }

                self.bytesSent += wgTotal;
                self.packetsSent++;
            }
        }
    }
}

- (void)runRxLoop
{
    uint8_t rxBuffer[1600 + 32];
    uint8_t ipPacket[1600];
    struct sockaddr_in from;
    socklen_t fromLen = sizeof(from);

    while (!_shouldStop && self.isRunning && self.udpSocket >= 0) {
        ssize_t n = recvfrom(self.udpSocket, rxBuffer, sizeof(rxBuffer), 0, (struct sockaddr *)&from, &fromLen);
        if (n <= 12 + TS_TAG_LEN) {
            usleep(2000);
            continue;
        }

        // WireGuard Data packet (Type 4)
        if (rxBuffer[0] == 4) {
            uint64_t counter = *(uint64_t *)(rxBuffer + 4);
            size_t cipherLen = n - 12 - TS_TAG_LEN;
            uint8_t *tag = rxBuffer + 12 + cipherLen;

            // Decrypt using matching peer
            for (TSWireGuardPeer *peer in self.peers) {
                if (peer.hasSharedKey) {
                    if (ts_chacha20_poly1305_decrypt(ipPacket, rxBuffer + 12, cipherLen, tag, NULL, 0, counter, peer->sharedKey)) {
                        BOOL isIPv6 = ((ipPacket[0] >> 4) == 6);
                        [self.utun writeIPPacket:ipPacket length:cipherLen isIPv6:isIPv6];
                        self.bytesReceived += n;
                        self.packetsReceived++;
                        break;
                    }
                }
            }
        }
    }
}

- (void)stop
{
    _shouldStop = YES;
    if (self.udpSocket >= 0) {
        close(self.udpSocket);
        self.udpSocket = -1;
    }
    self.isRunning = NO;
}

@end
