// Private export preparation only: configure a matching key pair locally.
#if __has_include("../../Config/TVAdbLocalConfig.h")
#include "../../Config/TVAdbLocalConfig.h"
#endif
#ifndef TV_LOCAL_ADB_PRIVATE_KEY_PEM
#define TV_LOCAL_ADB_PRIVATE_KEY_PEM ""
#endif
#ifndef TV_LOCAL_ADB_PUBLIC_KEY
#define TV_LOCAL_ADB_PUBLIC_KEY ""
#endif
#import "TVClient.h"
#import <AudioToolbox/AudioToolbox.h>
#include <sys/socket.h>
#include <netinet/in.h>
#include <netinet/tcp.h>
#include <arpa/inet.h>
#include <ifaddrs.h>
#include <unistd.h>
#include <fcntl.h>
#include "mbedtls/pk.h"
#include "mbedtls/rsa.h"
#include "mbedtls/entropy.h"
#include "mbedtls/ctr_drbg.h"
#include "mbedtls/md.h"

static const char *kAdbPrivateKeyPEM =
TV_LOCAL_ADB_PRIVATE_KEY_PEM;

static const char *kAdbPublicKey =
TV_LOCAL_ADB_PUBLIC_KEY;

typedef struct {
    uint32_t command;
    uint32_t arg0;
    uint32_t arg1;
    uint32_t data_length;
    uint32_t data_crc32;
    uint32_t magic;
} __attribute__((packed)) TVAdbHeader;

#define ADB_CMD_CNXN 0x4e584e43U
#define ADB_CMD_AUTH 0x48545541U
#define ADB_CMD_OPEN 0x4e45504fU
#define ADB_CMD_OKAY 0x59414b4fU
#define ADB_CMD_WRTE 0x45545257U
#define ADB_CMD_CLSE 0x45534c43U

static BOOL TVSignAdbToken(const uint8_t *token, size_t tokenLen, uint8_t outSig[256]) {
    if (tokenLen != 20 || !kAdbPrivateKeyPEM[0]) return NO;
    mbedtls_pk_context pk;
    mbedtls_entropy_context entropy;
    mbedtls_ctr_drbg_context ctr_drbg;
    mbedtls_pk_init(&pk);
    mbedtls_entropy_init(&entropy);
    mbedtls_ctr_drbg_init(&ctr_drbg);

    BOOL ok = NO;
    const char *pers = "tvremote_adb";
    if (mbedtls_ctr_drbg_seed(&ctr_drbg, mbedtls_entropy_func, &entropy, (const unsigned char *)pers, strlen(pers)) == 0) {
        if (mbedtls_pk_parse_key(&pk, (const unsigned char *)kAdbPrivateKeyPEM, strlen(kAdbPrivateKeyPEM) + 1, NULL, 0, mbedtls_ctr_drbg_random, &ctr_drbg) == 0) {
            mbedtls_rsa_context *rsa = mbedtls_pk_rsa(pk);
            if (rsa && mbedtls_rsa_pkcs1_sign(rsa, mbedtls_ctr_drbg_random, &ctr_drbg, MBEDTLS_MD_SHA1, 20, token, outSig) == 0) {
                ok = YES;
            }
        }
    }

    mbedtls_pk_free(&pk);
    mbedtls_ctr_drbg_free(&ctr_drbg);
    mbedtls_entropy_free(&entropy);
    return ok;
}

static BOOL TVSendAll(int sock, const void *buf, size_t len) {
    const uint8_t *p = (const uint8_t *)buf;
    size_t sent = 0;
    while (sent < len) {
        ssize_t n = send(sock, p + sent, len - sent, 0);
        if (n <= 0) return NO;
        sent += (size_t)n;
    }
    return YES;
}

static BOOL TVRecvAll(int sock, void *buf, size_t len) {
    uint8_t *p = (uint8_t *)buf;
    size_t got = 0;
    while (got < len) {
        ssize_t n = recv(sock, p + got, len - got, 0);
        if (n <= 0) return NO;
        got += (size_t)n;
    }
    return YES;
}

static BOOL TVAdbSendPacket(int sock, uint32_t cmd, uint32_t arg0, uint32_t arg1, const void *payload, uint32_t len) {
    uint32_t crc = 0;
    const uint8_t *bytes = (const uint8_t *)payload;
    for (uint32_t i = 0; i < len; i++) {
        crc += bytes[i];
    }
    TVAdbHeader hdr;
    hdr.command = cmd;
    hdr.arg0 = arg0;
    hdr.arg1 = arg1;
    hdr.data_length = len;
    hdr.data_crc32 = crc;
    hdr.magic = cmd ^ 0xffffffffU;
    if (!TVSendAll(sock, &hdr, sizeof(hdr))) return NO;
    if (len > 0 && payload) {
        if (!TVSendAll(sock, payload, len)) return NO;
    }
    return YES;
}

static BOOL TVAdbRecvPacket(int sock, TVAdbHeader *outHdr, NSMutableData **outData) {
    if (!TVRecvAll(sock, outHdr, sizeof(TVAdbHeader))) return NO;
    if (outHdr->data_length > 65536) return NO;
    NSMutableData *d = [NSMutableData dataWithLength:outHdr->data_length];
    if (outHdr->data_length > 0) {
        if (!TVRecvAll(sock, d.mutableBytes, outHdr->data_length)) return NO;
    }
    if (outData) *outData = d;
    return YES;
}

static BOOL TVCheckPortOpen(NSString *ip, int port, int timeoutMs) {
    if (ip.length == 0 || port <= 0) return NO;
    int s = socket(AF_INET, SOCK_STREAM, 0);
    if (s < 0) return NO;
    int flags = fcntl(s, F_GETFL, 0);
    fcntl(s, F_SETFL, flags | O_NONBLOCK);

    struct sockaddr_in sin;
    memset(&sin, 0, sizeof(sin));
    sin.sin_family = AF_INET;
    sin.sin_port = htons((uint16_t)port);
    inet_pton(AF_INET, [ip UTF8String], &sin.sin_addr);

    connect(s, (struct sockaddr *)&sin, sizeof(sin));
    fd_set wfds;
    FD_ZERO(&wfds);
    FD_SET(s, &wfds);
    struct timeval tv;
    tv.tv_sec = timeoutMs / 1000;
    tv.tv_usec = (timeoutMs % 1000) * 1000;
    BOOL open = NO;
    if (select(s + 1, NULL, &wfds, NULL, &tv) > 0) {
        int so_error = -1;
        socklen_t slen = sizeof(so_error);
        getsockopt(s, SOL_SOCKET, SO_ERROR, &so_error, &slen);
        if (so_error == 0) open = YES;
    }
    close(s);
    return open;
}

@implementation TVDiscoveredDevice
@end

@interface TVClient () {
    NSMutableArray *_browsers;
    NSMutableArray *_resolvingServices;
    dispatch_queue_t _adbQueue;
    int _adbSock;
    NSString *_adbConnectedHost;
    NSInteger _adbConnectedPort;
    uint32_t _adbLocalStreamId;
}
@property (nonatomic, strong, readwrite) NSMutableArray *discoveredDevices;
@end

@implementation TVClient

+ (instancetype)sharedClient {
    static TVClient *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[TVClient alloc] init];
    });
    return instance;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _adbQueue = dispatch_queue_create("com.ios6.tvremote.adb", DISPATCH_QUEUE_SERIAL);
        _adbSock = -1;
        _adbLocalStreamId = 10;

        NSUserDefaults *defs = [NSUserDefaults standardUserDefaults];
        _deviceName = [defs stringForKey:TV_PREF_DEVICE_NAME] ?: @"Android TV";
        _host = [defs stringForKey:TV_PREF_HOST] ?: TV_DEFAULT_HOST;
        _port = [defs integerForKey:TV_PREF_PORT];
        if (_port == 0) _port = TV_DEFAULT_PORT;
        _protocol = [defs stringForKey:TV_PREF_PROTO] ?: TV_DEFAULT_PROTO;

        // Normalize legacy "ADB" or old default 192.168.1.101:8060
        if ([_protocol isEqualToString:@"ADB"]) _protocol = @"Android";
        if ([_host isEqualToString:@"192.168.1.101"] || ([_protocol isEqualToString:@"Roku"] && !TVCheckPortOpen(_host, 8060, 150))) {
            if (TVCheckPortOpen(@"192.168.1.100", 5555, 250)) {
                _host = @"192.168.1.100";
                _port = 5555;
                _protocol = @"Android";
                _deviceName = @"Android TV (192.168.1.100)";
                [defs setObject:_deviceName forKey:TV_PREF_DEVICE_NAME];
                [defs setObject:_host forKey:TV_PREF_HOST];
                [defs setInteger:_port forKey:TV_PREF_PORT];
                [defs setObject:_protocol forKey:TV_PREF_PROTO];
                [defs synchronize];
            }
        } else if (TVCheckPortOpen(_host, 5555, 200)) {
            _port = 5555;
            _protocol = @"Android";
        }

        _discoveredDevices = [NSMutableArray array];
        _browsers = [NSMutableArray array];
        _resolvingServices = [NSMutableArray array];
    }
    return self;
}

#pragma mark - Persistent ADB Session Management

- (void)closeAdbLocked {
    if (_adbSock >= 0) {
        close(_adbSock);
        _adbSock = -1;
    }
    _adbConnectedHost = nil;
    _adbConnectedPort = 0;
}

- (BOOL)ensureAdbConnectedToHost:(NSString *)host port:(NSInteger)port {
    if (port <= 0 || port == 8008 || port == 8080 || port == 6466) port = 5555;
    if (_adbSock >= 0 && [_adbConnectedHost isEqualToString:host] && _adbConnectedPort == port) {
        return YES;
    }
    [self closeAdbLocked];

    int sock = socket(AF_INET, SOCK_STREAM, 0);
    if (sock < 0) return NO;

    int one = 1;
    setsockopt(sock, IPPROTO_TCP, TCP_NODELAY, &one, sizeof(one));
    struct timeval tv;
    tv.tv_sec = 3;
    tv.tv_usec = 0;
    setsockopt(sock, SOL_SOCKET, SO_RCVTIMEO, (const char *)&tv, sizeof(tv));
    setsockopt(sock, SOL_SOCKET, SO_SNDTIMEO, (const char *)&tv, sizeof(tv));

    struct sockaddr_in serv;
    memset(&serv, 0, sizeof(serv));
    serv.sin_family = AF_INET;
    serv.sin_port = htons((uint16_t)port);
    if (inet_pton(AF_INET, [host UTF8String], &serv.sin_addr) <= 0) {
        close(sock);
        return NO;
    }

    if (connect(sock, (struct sockaddr *)&serv, sizeof(serv)) != 0) {
        close(sock);
        return NO;
    }

    const char *banner = "host::\0";
    if (!TVAdbSendPacket(sock, ADB_CMD_CNXN, 0x01000000U, 4096, banner, 7)) {
        close(sock);
        return NO;
    }

    TVAdbHeader hdr;
    NSMutableData *payload = nil;
    if (!TVAdbRecvPacket(sock, &hdr, &payload)) {
        close(sock);
        return NO;
    }

    if (hdr.command == ADB_CMD_AUTH && hdr.arg0 == 1 && payload.length == 20) {
        uint8_t sig[256];
        if (TVSignAdbToken((const uint8_t *)payload.bytes, payload.length, sig)) {
            if (!TVAdbSendPacket(sock, ADB_CMD_AUTH, 2, 0, sig, sizeof(sig))) {
                close(sock);
                return NO;
            }
            if (!TVAdbRecvPacket(sock, &hdr, &payload)) {
                close(sock);
                return NO;
            }
        }
        // If TV does not recognize our RSA signature yet, send our public key (triggers "Allow USB debugging?" on TV)
        if (hdr.command == ADB_CMD_AUTH && hdr.arg0 == 1) {
            uint32_t pubLen = (uint32_t)strlen(kAdbPublicKey) + 1;
            if (!TVAdbSendPacket(sock, ADB_CMD_AUTH, 3, 0, kAdbPublicKey, pubLen)) {
                close(sock);
                return NO;
            }
            struct timeval pairTv = { 12, 0 };
            setsockopt(sock, SOL_SOCKET, SO_RCVTIMEO, (const char *)&pairTv, sizeof(pairTv));
            if (!TVAdbRecvPacket(sock, &hdr, &payload)) {
                close(sock);
                return NO;
            }
            setsockopt(sock, SOL_SOCKET, SO_RCVTIMEO, (const char *)&tv, sizeof(tv));
        }
    }

    if (hdr.command != ADB_CMD_CNXN) {
        close(sock);
        return NO;
    }

    _adbSock = sock;
    _adbConnectedHost = [host copy];
    _adbConnectedPort = port;
    return YES;
}

- (BOOL)executeAdbShellCommand:(NSString *)shellCmd onHost:(NSString *)host port:(NSInteger)port {
    if (shellCmd.length == 0) return NO;
    for (int attempt = 0; attempt < 2; attempt++) {
        if (![self ensureAdbConnectedToHost:host port:port]) {
            continue;
        }
        uint32_t localId = ++_adbLocalStreamId;
        NSString *openStr = [NSString stringWithFormat:@"shell:%@", shellCmd];
        const char *utf8 = [openStr UTF8String];
        uint32_t len = (uint32_t)strlen(utf8) + 1;

        if (!TVAdbSendPacket(_adbSock, ADB_CMD_OPEN, localId, 0, utf8, len)) {
            [self closeAdbLocked];
            continue;
        }

        BOOL gotResponse = NO;
        for (int i = 0; i < 8; i++) {
            TVAdbHeader hdr;
            NSMutableData *data = nil;
            if (!TVAdbRecvPacket(_adbSock, &hdr, &data)) {
                [self closeAdbLocked];
                break;
            }
            gotResponse = YES;
            if (hdr.command == ADB_CMD_WRTE) {
                TVAdbSendPacket(_adbSock, ADB_CMD_OKAY, localId, hdr.arg0, NULL, 0);
            } else if (hdr.command == ADB_CMD_CLSE) {
                TVAdbSendPacket(_adbSock, ADB_CMD_CLSE, localId, hdr.arg0, NULL, 0);
                break;
            }
        }
        if (gotResponse) return YES;
    }
    return NO;
}

#pragma mark - Bonjour & LAN Device Discovery

- (void)registerDiscoveredDeviceName:(NSString *)name host:(NSString *)host port:(NSInteger)port protocol:(NSString *)proto {
    if (host.length == 0) return;
    if ([proto isEqualToString:@"ADB"]) proto = @"Android";

    for (NSUInteger i = 0; i < _discoveredDevices.count; i++) {
        TVDiscoveredDevice *existing = _discoveredDevices[i];
        if ([existing.host isEqualToString:host]) {
            // Prefer Android (ADB 5555) over generic HTTP on the same IP
            if ([proto isEqualToString:@"Android"] && ![existing.protocol isEqualToString:@"Android"]) {
                existing.protocol = @"Android";
                existing.port = 5555;
                if (name.length > 0) existing.name = name;
                if ([self.delegate respondsToSelector:@selector(tvClientDiscoveredDevicesUpdated:)]) {
                    [self.delegate tvClientDiscoveredDevicesUpdated:[_discoveredDevices copy]];
                }
            }
            return;
        }
    }

    TVDiscoveredDevice *dev = [[TVDiscoveredDevice alloc] init];
    dev.name = name.length > 0 ? name : [NSString stringWithFormat:@"%@ (%@)", proto, host];
    dev.host = host;
    dev.port = port;
    dev.protocol = proto;
    [_discoveredDevices addObject:dev];

    // Auto-select if current host matches this IP with wrong protocol or is default
    if ([self.host isEqualToString:host] && [proto isEqualToString:@"Android"] && ![self.protocol isEqualToString:@"Android"]) {
        [self selectDevice:dev];
    }

    if ([self.delegate respondsToSelector:@selector(tvClientDiscoveredDevicesUpdated:)]) {
        [self.delegate tvClientDiscoveredDevicesUpdated:[_discoveredDevices copy]];
    }
}

- (void)startDiscovery {
    [self stopDiscovery];
    [_discoveredDevices removeAllObjects];

    NSArray *serviceTypes = @[
        @"_androidtvremote2._tcp.",
        @"_googlecast._tcp.",
        @"_airplay._tcp.",
        @"_touch-able._tcp.",
        @"_roku-rcp._tcp.",
        @"_http._tcp."
    ];

    for (NSString *st in serviceTypes) {
        NSNetServiceBrowser *browser = [[NSNetServiceBrowser alloc] init];
        browser.delegate = self;
        [browser searchForServicesOfType:st inDomain:@"local."];
        [_browsers addObject:browser];
    }

    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        NSString *subnetPrefix = @"192.168.1.";
        struct ifaddrs *interfaces = NULL;
        if (getifaddrs(&interfaces) == 0) {
            struct ifaddrs *temp = interfaces;
            while (temp != NULL) {
                if (temp->ifa_addr && temp->ifa_addr->sa_family == AF_INET) {
                    NSString *ifName = [NSString stringWithUTF8String:temp->ifa_name];
                    if ([ifName hasPrefix:@"en"]) {
                        char ipBuf[INET_ADDRSTRLEN];
                        struct sockaddr_in *s4 = (struct sockaddr_in *)temp->ifa_addr;
                        inet_ntop(AF_INET, &s4->sin_addr, ipBuf, INET_ADDRSTRLEN);
                        NSString *localIP = [NSString stringWithUTF8String:ipBuf];
                        NSArray *parts = [localIP componentsSeparatedByString:@"."];
                        if (parts.count == 4) {
                            subnetPrefix = [NSString stringWithFormat:@"%@.%@.%@.", parts[0], parts[1], parts[2]];
                        }
                        break;
                    }
                }
                temp = temp->ifa_next;
            }
            freeifaddrs(interfaces);
        }

        // Check port 5555 (Android TV ADB) first so Android TVs always register with Android protocol
        int portsToCheck[] = { 5555, 7000, 8060, 8080 };
        for (int hostId = 1; hostId <= 254; hostId += 32) {
            int maxId = (hostId + 31 <= 254) ? (hostId + 31) : 254;
            int count = (maxId - hostId + 1) * 4;
            int *socks = (int *)malloc(sizeof(int) * count);
            int *hosts = (int *)malloc(sizeof(int) * count);
            int *ports = (int *)malloc(sizeof(int) * count);
            int idx = 0;
            for (int h = hostId; h <= maxId; h++) {
                NSString *ip = [NSString stringWithFormat:@"%@%d", subnetPrefix, h];
                struct in_addr addr;
                inet_pton(AF_INET, [ip UTF8String], &addr);
                for (int p = 0; p < 4; p++) {
                    int s = socket(AF_INET, SOCK_STREAM, 0);
                    if (s >= 0) {
                        int flags = fcntl(s, F_GETFL, 0);
                        fcntl(s, F_SETFL, flags | O_NONBLOCK);
                        struct sockaddr_in sin;
                        memset(&sin, 0, sizeof(sin));
                        sin.sin_family = AF_INET;
                        sin.sin_port = htons((uint16_t)portsToCheck[p]);
                        sin.sin_addr = addr;
                        connect(s, (struct sockaddr *)&sin, sizeof(sin));
                        socks[idx] = s;
                        hosts[idx] = h;
                        ports[idx] = portsToCheck[p];
                        idx++;
                    }
                }
            }
            usleep(120000);
            for (int i = 0; i < idx; i++) {
                int s = socks[i];
                fd_set wfds;
                FD_ZERO(&wfds);
                FD_SET(s, &wfds);
                struct timeval tv = {0, 0};
                if (select(s + 1, NULL, &wfds, NULL, &tv) > 0) {
                    int so_error = -1;
                    socklen_t len = sizeof(so_error);
                    getsockopt(s, SOL_SOCKET, SO_ERROR, &so_error, &len);
                    if (so_error == 0) {
                        NSString *foundIP = [NSString stringWithFormat:@"%@%d", subnetPrefix, hosts[i]];
                        int foundPort = ports[i];
                        dispatch_async(dispatch_get_main_queue(), ^{
                            NSString *proto = @"HTTP";
                            NSString *devName = [NSString stringWithFormat:@"Smart TV (%@)", foundIP];
                            if (foundPort == 5555) {
                                proto = @"Android";
                                devName = [NSString stringWithFormat:@"Android TV (%@)", foundIP];
                            } else if (foundPort == 7000) {
                                proto = @"AppleTV";
                                devName = [NSString stringWithFormat:@"AirPlay TV (%@)", foundIP];
                            } else if (foundPort == 8060) {
                                proto = @"Roku";
                                devName = [NSString stringWithFormat:@"Roku TV (%@)", foundIP];
                            }
                            [self registerDiscoveredDeviceName:devName host:foundIP port:foundPort protocol:proto];
                        });
                    }
                }
                close(s);
            }
            free(socks);
            free(hosts);
            free(ports);
        }
    });
}

- (void)stopDiscovery {
    for (NSNetServiceBrowser *b in _browsers) {
        [b stop];
    }
    [_browsers removeAllObjects];
    for (NSNetService *s in _resolvingServices) {
        [s stop];
    }
    [_resolvingServices removeAllObjects];
}

- (void)netServiceBrowser:(NSNetServiceBrowser *)browser didFindService:(NSNetService *)service moreComing:(BOOL)moreComing {
    service.delegate = self;
    [service resolveWithTimeout:4.0];
    [_resolvingServices addObject:service];
}

- (void)netServiceDidResolveAddress:(NSNetService *)service {
    NSString *name = service.name;
    NSString *type = service.type;
    NSInteger port = service.port;

    NSString *ipAddress = nil;
    for (NSData *addrData in service.addresses) {
        struct sockaddr_in *sock = (struct sockaddr_in *)[addrData bytes];
        if (sock->sin_family == AF_INET) {
            char ipBuf[INET_ADDRSTRLEN];
            inet_ntop(AF_INET, &(sock->sin_addr), ipBuf, INET_ADDRSTRLEN);
            ipAddress = [NSString stringWithUTF8String:ipBuf];
            break;
        }
    }

    if (ipAddress.length > 0) {
        dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
            NSString *proto = @"HTTP";
            NSInteger resolvedPort = port;
            if ([type rangeOfString:@"androidtv"].location != NSNotFound ||
                [type rangeOfString:@"googlecast"].location != NSNotFound ||
                TVCheckPortOpen(ipAddress, 5555, 250)) {
                proto = @"Android";
                resolvedPort = 5555;
            } else if ([type rangeOfString:@"airplay"].location != NSNotFound || [type rangeOfString:@"touch-able"].location != NSNotFound) {
                proto = @"AppleTV";
                if (resolvedPort <= 0) resolvedPort = 7000;
            } else if ([type rangeOfString:@"roku"].location != NSNotFound) {
                proto = @"Roku";
                if (resolvedPort <= 0) resolvedPort = 8060;
            }
            dispatch_async(dispatch_get_main_queue(), ^{
                [self registerDiscoveredDeviceName:name host:ipAddress port:resolvedPort protocol:proto];
            });
        });
    }

    [_resolvingServices removeObject:service];
}

- (void)selectDevice:(TVDiscoveredDevice *)device {
    if (!device) return;
    self.deviceName = device.name;
    self.host = device.host;
    self.port = device.port;
    self.protocol = [device.protocol isEqualToString:@"ADB"] ? @"Android" : device.protocol;

    NSUserDefaults *defs = [NSUserDefaults standardUserDefaults];
    [defs setObject:self.deviceName forKey:TV_PREF_DEVICE_NAME];
    [defs setObject:self.host forKey:TV_PREF_HOST];
    [defs setInteger:self.port forKey:TV_PREF_PORT];
    [defs setObject:self.protocol forKey:TV_PREF_PROTO];
    [defs synchronize];
}

#pragma mark - Command Dispatch

- (void)sendKeyCode:(TVKeyCode)keyCode {
    AudioServicesPlaySystemSound(1104);

    NSString *host = self.host;
    NSInteger port = self.port;
    NSString *proto = self.protocol;

    dispatch_async(_adbQueue, ^{
        if ([proto isEqualToString:@"Android"] || [proto isEqualToString:@"ADB"] || port == 5555) {
            NSString *cmd = [NSString stringWithFormat:@"input keyevent %ld", (long)keyCode];
            [self executeAdbShellCommand:cmd onHost:host port:5555];
        } else if ([proto isEqualToString:@"Roku"]) {
            NSString *rokuKey = @"Select";
            switch (keyCode) {
                case TVKeyCodeUp: rokuKey = @"Up"; break;
                case TVKeyCodeDown: rokuKey = @"Down"; break;
                case TVKeyCodeLeft: rokuKey = @"Left"; break;
                case TVKeyCodeRight: rokuKey = @"Right"; break;
                case TVKeyCodeCenter: rokuKey = @"Select"; break;
                case TVKeyCodeBack: rokuKey = @"Back"; break;
                case TVKeyCodeHome: rokuKey = @"Home"; break;
                case TVKeyCodeMenu: rokuKey = @"Info"; break;
                case TVKeyCodeVolumeUp: rokuKey = @"VolumeUp"; break;
                case TVKeyCodeVolumeDown: rokuKey = @"VolumeDown"; break;
                case TVKeyCodeMute: rokuKey = @"VolumeMute"; break;
                case TVKeyCodePlayPause: rokuKey = @"Play"; break;
                case TVKeyCodePower: rokuKey = @"Power"; break;
                case TVKeyCodeRewind: rokuKey = @"Rev"; break;
                case TVKeyCodeFastForward: rokuKey = @"Fwd"; break;
            }
            NSString *urlStr = [NSString stringWithFormat:@"http://%@:%ld/keypress/%@", host, (long)port, rokuKey];
            NSURL *url = [NSURL URLWithString:urlStr];
            NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:url cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:2.0];
            [req setHTTPMethod:@"POST"];
            [NSURLConnection sendSynchronousRequest:req returningResponse:nil error:nil];
        } else if ([proto isEqualToString:@"AppleTV"]) {
            NSString *cmd = @"playpause";
            switch (keyCode) {
                case TVKeyCodePlayPause: cmd = @"rate?value=0"; break;
                case TVKeyCodeVolumeUp: cmd = @"volume?value=1.0"; break;
                case TVKeyCodeVolumeDown: cmd = @"volume?value=0.5"; break;
                default: cmd = @"playback-info"; break;
            }
            NSString *urlStr = [NSString stringWithFormat:@"http://%@:%ld/%@", host, (long)port, cmd];
            NSURL *url = [NSURL URLWithString:urlStr];
            NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:url cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:2.0];
            [req setHTTPMethod:@"POST"];
            [req setValue:@"MediaControl/1.0" forHTTPHeaderField:@"User-Agent"];
            [NSURLConnection sendSynchronousRequest:req returningResponse:nil error:nil];
        } else {
            // If HTTP is selected but port 5555 is actually open on the target TV, fallback to Android ADB automatically
            if (TVCheckPortOpen(host, 5555, 200)) {
                NSString *cmd = [NSString stringWithFormat:@"input keyevent %ld", (long)keyCode];
                [self executeAdbShellCommand:cmd onHost:host port:5555];
            } else {
                NSString *urlStr = [NSString stringWithFormat:@"http://%@:%ld/api/key?code=%ld", host, (long)port, (long)keyCode];
                NSURL *url = [NSURL URLWithString:urlStr];
                NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:url cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:2.0];
                [req setHTTPMethod:@"POST"];
                [NSURLConnection sendSynchronousRequest:req returningResponse:nil error:nil];
            }
        }

        dispatch_async(dispatch_get_main_queue(), ^{
            if ([self.delegate respondsToSelector:@selector(tvClientDidSendKey:)]) {
                [self.delegate tvClientDidSendKey:keyCode];
            }
        });
    });
}

- (void)sendText:(NSString *)text {
    if (text.length == 0) return;
    NSString *host = self.host;
    NSInteger port = self.port;
    NSString *proto = self.protocol;

    dispatch_async(_adbQueue, ^{
        if ([proto isEqualToString:@"Android"] || [proto isEqualToString:@"ADB"] || port == 5555 || TVCheckPortOpen(host, 5555, 200)) {
            NSString *escaped = [text stringByReplacingOccurrencesOfString:@" " withString:@"%s"];
            escaped = [escaped stringByReplacingOccurrencesOfString:@"'" withString:@""];
            escaped = [escaped stringByReplacingOccurrencesOfString:@"\"" withString:@""];
            NSString *cmd = [NSString stringWithFormat:@"input text '%@'", escaped];
            [self executeAdbShellCommand:cmd onHost:host port:5555];
        } else if ([proto isEqualToString:@"Roku"]) {
            for (NSUInteger i = 0; i < text.length; i++) {
                NSString *charStr = [text substringWithRange:NSMakeRange(i, 1)];
                NSString *encoded = [charStr stringByAddingPercentEscapesUsingEncoding:NSUTF8StringEncoding];
                NSString *urlStr = [NSString stringWithFormat:@"http://%@:%ld/keypress/Lit_%@", host, (long)port, encoded];
                NSURL *url = [NSURL URLWithString:urlStr];
                NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:url cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:1.5];
                [req setHTTPMethod:@"POST"];
                [NSURLConnection sendSynchronousRequest:req returningResponse:nil error:nil];
                usleep(50000);
            }
        } else if ([proto isEqualToString:@"HTTP"]) {
            NSString *encoded = [text stringByAddingPercentEscapesUsingEncoding:NSUTF8StringEncoding];
            NSString *urlStr = [NSString stringWithFormat:@"http://%@:%ld/api/text?text=%@", host, (long)port, encoded];
            NSURL *url = [NSURL URLWithString:urlStr];
            NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:url cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:2.0];
            [req setHTTPMethod:@"POST"];
            [NSURLConnection sendSynchronousRequest:req returningResponse:nil error:nil];
        }
    });
}

- (void)sendMouseClick {
    [self sendKeyCode:TVKeyCodeCenter];
}

- (void)sendMouseMoveX:(int)dx y:(int)dy {
    if (abs(dx) > abs(dy)) {
        if (dx > 20) [self sendKeyCode:TVKeyCodeRight];
        else if (dx < -20) [self sendKeyCode:TVKeyCodeLeft];
    } else {
        if (dy > 20) [self sendKeyCode:TVKeyCodeDown];
        else if (dy < -20) [self sendKeyCode:TVKeyCodeUp];
    }
}

- (void)pingActiveHostWithCompletion:(void (^)(BOOL isOnline))completion {
    if (!completion) return;
    NSString *host = self.host;
    NSInteger port = self.port;

    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        BOOL online = TVCheckPortOpen(host, (int)port, 1200);
        if (!online && port != 5555) {
            online = TVCheckPortOpen(host, 5555, 800);
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            completion(online);
        });
    });
}

@end
