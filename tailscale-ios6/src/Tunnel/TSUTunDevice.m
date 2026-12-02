#pragma clang diagnostic ignored "-Wunguarded-availability"
#import "TSUTunDevice.h"
#import "TSCommon.h"

#include <sys/types.h>
#include <sys/socket.h>
#include <sys/ioctl.h>
#include <sys/uio.h>
#include <sys/wait.h>
#include <net/if.h>
#include <netinet/in.h>
#include <arpa/inet.h>
#include <fcntl.h>
#include <unistd.h>
#include <errno.h>
#include <spawn.h>

extern char **environ;

#ifndef PF_SYSTEM
#define PF_SYSTEM 32
#endif

#ifndef AF_SYSTEM
#define AF_SYSTEM 32
#endif

#ifndef SYSPROTO_CONTROL
#define SYSPROTO_CONTROL 2
#endif

#ifndef AF_SYS_CONTROL
#define AF_SYS_CONTROL 2
#endif

#ifndef UTUN_CONTROL_NAME
#define UTUN_CONTROL_NAME "com.apple.net.utun_control"
#endif

#ifndef UTUN_OPT_IFNAME
#define UTUN_OPT_IFNAME 2
#endif

struct ctl_info {
    uint32_t ctl_id;
    char     ctl_name[96];
};

struct sockaddr_ctl {
    uint8_t  sc_len;
    uint8_t  sc_family;
    uint16_t ss_sysaddr;
    uint32_t sc_id;
    uint32_t sc_unit;
    uint32_t sc_reserved[5];
};

#ifndef CTLIOCGINFO
#define CTLIOCGINFO _IOWR('N', 3, struct ctl_info)
#endif

struct ts_in_aliasreq {
    char               ifra_name[IFNAMSIZ];
    struct sockaddr_in ifra_addr;
    struct sockaddr_in ifra_broadaddr;
    struct sockaddr_in ifra_mask;
};

#ifndef SIOCAIFADDR
#define SIOCAIFADDR _IOW('i', 26, struct ts_in_aliasreq)
#endif

/* BSD PF_ROUTE structures for XNU */
#define TS_RTM_VERSION 5
#define TS_RTM_ADD     0x1
#define TS_RTF_UP      0x1
#define TS_RTF_GATEWAY 0x2
#define TS_RTF_STATIC  0x800
#define TS_RTA_DST     0x1
#define TS_RTA_GATEWAY 0x2
#define TS_RTA_NETMASK 0x4

struct ts_rt_msghdr {
    u_short rtm_msglen;
    u_char  rtm_version;
    u_char  rtm_type;
    u_short rtm_index;
    int     rtm_flags;
    int     rtm_addrs;
    pid_t   rtm_pid;
    int     rtm_seq;
    int     rtm_errno;
    int     rtm_use;
    uint32_t rtm_inits;
    struct {
        uint32_t rmx_locks;
        uint32_t rmx_mtu;
        uint32_t rmx_hopcount;
        int32_t  rmx_expire;
        uint32_t rmx_recvpipe;
        uint32_t rmx_sendpipe;
        uint32_t rmx_ssthresh;
        uint32_t rmx_rtt;
        uint32_t rmx_rttvar;
        uint32_t rmx_pksent;
        uint32_t rmx_filler[4];
    } rtm_rmx;
};

static int TSAddBSDRoute(const char *net_ip, const char *netmask_ip, const char *gateway_ip, const char *ifname)
{
    int rtsock = socket(PF_ROUTE, SOCK_RAW, AF_INET);
    if (rtsock < 0) return -1;

    struct {
        struct ts_rt_msghdr hdr;
        struct sockaddr_in  dst;
        struct sockaddr_in  gw;
        struct sockaddr_in  mask;
    } msg;

    memset(&msg, 0, sizeof(msg));
    msg.hdr.rtm_msglen  = sizeof(msg);
    msg.hdr.rtm_version = TS_RTM_VERSION;
    msg.hdr.rtm_type    = TS_RTM_ADD;
    msg.hdr.rtm_index   = ifname ? if_nametoindex(ifname) : 0;
    msg.hdr.rtm_flags   = TS_RTF_UP | TS_RTF_STATIC;
    msg.hdr.rtm_addrs   = TS_RTA_DST | TS_RTA_GATEWAY | TS_RTA_NETMASK;
    msg.hdr.rtm_pid     = getpid();
    msg.hdr.rtm_seq     = 1;

    msg.dst.sin_len    = sizeof(struct sockaddr_in);
    msg.dst.sin_family = AF_INET;
    inet_pton(AF_INET, net_ip, &msg.dst.sin_addr);

    msg.gw.sin_len    = sizeof(struct sockaddr_in);
    msg.gw.sin_family = AF_INET;
    inet_pton(AF_INET, gateway_ip, &msg.gw.sin_addr);

    msg.mask.sin_len    = sizeof(struct sockaddr_in);
    msg.mask.sin_family = AF_INET;
    inet_pton(AF_INET, netmask_ip, &msg.mask.sin_addr);

    ssize_t w = write(rtsock, &msg, sizeof(msg));
    close(rtsock);
    return (w > 0) ? 0 : -1;
}

static int TSRecvFDAndIfname(int sock_in, char *ifname_out)
{
    struct msghdr msg;
    struct iovec iov[1];
    char buf[IFNAMSIZ];
    memset(buf, 0, sizeof(buf));

    iov[0].iov_base = buf;
    iov[0].iov_len  = sizeof(buf);

    union {
        struct cmsghdr cm;
        char control[CMSG_SPACE(sizeof(int))];
    } control_un;

    memset(&msg, 0, sizeof(msg));
    memset(&control_un, 0, sizeof(control_un));

    msg.msg_iov        = iov;
    msg.msg_iovlen     = 1;
    msg.msg_control    = control_un.control;
    msg.msg_controllen = sizeof(control_un.control);

    ssize_t n = recvmsg(sock_in, &msg, 0);
    if (n <= 0) return -1;

    struct cmsghdr *cmptr = CMSG_FIRSTHDR(&msg);
    if (!cmptr || cmptr->cmsg_len != CMSG_LEN(sizeof(int)) ||
        cmptr->cmsg_level != SOL_SOCKET || cmptr->cmsg_type != SCM_RIGHTS) {
        return -1;
    }

    int received_fd = *((int *)CMSG_DATA(cmptr));
    if (ifname_out) {
        strncpy(ifname_out, buf, IFNAMSIZ - 1);
        ifname_out[IFNAMSIZ - 1] = '\0';
    }
    return received_fd;
}

@interface TSUTunDevice ()
@property (nonatomic) int fd;
@property (nonatomic, copy) NSString *interfaceName;
@property (nonatomic, copy) NSString *assignedIP;
@property (nonatomic) BOOL isUp;
@end

@implementation TSUTunDevice

- (instancetype)init
{
    self = [super init];
    if (self) {
        _fd = -1;
    }
    return self;
}

- (void)dealloc
{
    [self teardown];
}

- (NSString *)helperPath
{
    NSString *bundleHelper = [[[NSBundle mainBundle] bundlePath] stringByAppendingPathComponent:@"tstunhelper"];
    if ([[NSFileManager defaultManager] isExecutableFileAtPath:bundleHelper]) {
        return bundleHelper;
    }
    if ([[NSFileManager defaultManager] isExecutableFileAtPath:@"/Applications/Tailscale.app/tstunhelper"]) {
        return @"/Applications/Tailscale.app/tstunhelper";
    }
    if ([[NSFileManager defaultManager] isExecutableFileAtPath:@"/var/jb/Applications/Tailscale.app/tstunhelper"]) {
        return @"/var/jb/Applications/Tailscale.app/tstunhelper";
    }
    return bundleHelper;
}

- (BOOL)openTunnelViaHelperWithIP:(NSString *)ip error:(NSError **)error
{
    NSString *helper = [self helperPath];
    int sv[2] = {-1, -1};
    if (socketpair(AF_UNIX, SOCK_STREAM, 0, sv) < 0) {
        if (error) *error = TSMakeError(errno, @"socketpair() failed");
        return NO;
    }

    posix_spawn_file_actions_t actions;
    posix_spawn_file_actions_init(&actions);
    posix_spawn_file_actions_adddup2(&actions, sv[1], STDOUT_FILENO);
    posix_spawn_file_actions_addclose(&actions, sv[0]);
    posix_spawn_file_actions_addclose(&actions, sv[1]);

    const char *helperCStr = [helper UTF8String];
    const char *ipCStr = [ip UTF8String] ?: "100.120.30.99";
    char * const argv[] = { (char *)"tstunhelper", (char *)"open", (char *)ipCStr, NULL };

    pid_t pid = 0;
    int spawnErr = posix_spawn(&pid, helperCStr, &actions, NULL, argv, environ);
    posix_spawn_file_actions_destroy(&actions);
    close(sv[1]);

    if (spawnErr != 0) {
        close(sv[0]);
        if (error) *error = TSMakeError(spawnErr, [NSString stringWithFormat:@"posix_spawn(tstunhelper) failed: %s", strerror(spawnErr)]);
        return NO;
    }

    char ifname[IFNAMSIZ] = {0};
    int utun_fd = TSRecvFDAndIfname(sv[0], ifname);
    close(sv[0]);

    int status = 0;
    waitpid(pid, &status, 0);

    if (utun_fd < 0 || !ifname[0]) {
        int exitCode = WIFEXITED(status) ? WEXITSTATUS(status) : -1;
        if (error) *error = TSMakeError(exitCode, [NSString stringWithFormat:@"tstunhelper failed to open utun (exit %d)", exitCode]);
        return NO;
    }

    int flags = fcntl(utun_fd, F_GETFL, 0);
    fcntl(utun_fd, F_SETFL, flags | O_NONBLOCK);

    self.fd = utun_fd;
    self.interfaceName = [NSString stringWithUTF8String:ifname];
    self.assignedIP = ip;
    self.isUp = YES;

    TSLog(@"Opened Darwin utun interface via tstunhelper: %@ (fd=%d, IP=%@)", self.interfaceName, utun_fd, ip);
    return YES;
}

- (BOOL)openTunnelWithIP:(NSString *)ip error:(NSError **)error
{
    [self teardown];

    if (geteuid() != 0) {
        return [self openTunnelViaHelperWithIP:ip error:error];
    }

    int sock = socket(PF_SYSTEM, SOCK_DGRAM, SYSPROTO_CONTROL);
    if (sock < 0) {
        if (error) *error = TSMakeError(errno, [NSString stringWithFormat:@"Failed to open SYSPROTO_CONTROL socket: %s", strerror(errno)]);
        return NO;
    }

    struct ctl_info ctl;
    memset(&ctl, 0, sizeof(ctl));
    strncpy(ctl.ctl_name, UTUN_CONTROL_NAME, sizeof(ctl.ctl_name));

    if (ioctl(sock, CTLIOCGINFO, &ctl) < 0) {
        close(sock);
        if (error) *error = TSMakeError(errno, [NSString stringWithFormat:@"ioctl(CTLIOCGINFO) failed: %s", strerror(errno)]);
        return NO;
    }

    struct sockaddr_ctl sc;
    memset(&sc, 0, sizeof(sc));
    sc.sc_len = sizeof(sc);
    sc.sc_family = AF_SYSTEM;
    sc.ss_sysaddr = AF_SYS_CONTROL;
    sc.sc_id = ctl.ctl_id;
    sc.sc_unit = 0;

    if (connect(sock, (struct sockaddr *)&sc, sizeof(sc)) < 0) {
        close(sock);
        if (error) *error = TSMakeError(errno, [NSString stringWithFormat:@"connect(utun_control) failed: %s", strerror(errno)]);
        return NO;
    }

    char ifname[IFNAMSIZ] = {0};
    socklen_t ifname_len = sizeof(ifname);
    if (getsockopt(sock, SYSPROTO_CONTROL, UTUN_OPT_IFNAME, ifname, &ifname_len) < 0) {
        close(sock);
        if (error) *error = TSMakeError(errno, [NSString stringWithFormat:@"getsockopt(UTUN_OPT_IFNAME) failed: %s", strerror(errno)]);
        return NO;
    }

    int flags = fcntl(sock, F_GETFL, 0);
    fcntl(sock, F_SETFL, flags | O_NONBLOCK);

    self.fd = sock;
    self.interfaceName = [NSString stringWithUTF8String:ifname];
    self.assignedIP = ip;
    self.isUp = YES;

    TSLog(@"Opened Darwin utun interface: %@", self.interfaceName);
    [self configureInterfaceIP:ip];

    return YES;
}

- (void)configureInterfaceIP:(NSString *)ip
{
    if (!self.interfaceName.length || !ip.length) return;

    int s = socket(AF_INET, SOCK_DGRAM, 0);
    if (s >= 0) {
        struct ts_in_aliasreq ifra;
        memset(&ifra, 0, sizeof(ifra));
        strncpy(ifra.ifra_name, [self.interfaceName UTF8String], IFNAMSIZ - 1);

        struct sockaddr_in *addr = (struct sockaddr_in *)&ifra.ifra_addr;
        addr->sin_len = sizeof(struct sockaddr_in);
        addr->sin_family = AF_INET;
        inet_pton(AF_INET, [ip UTF8String], &addr->sin_addr);

        struct sockaddr_in *mask = (struct sockaddr_in *)&ifra.ifra_mask;
        mask->sin_len = sizeof(struct sockaddr_in);
        mask->sin_family = AF_INET;
        inet_pton(AF_INET, "255.192.0.0", &mask->sin_addr);

        struct sockaddr_in *dst = (struct sockaddr_in *)&ifra.ifra_broadaddr;
        dst->sin_len = sizeof(struct sockaddr_in);
        dst->sin_family = AF_INET;
        inet_pton(AF_INET, [ip UTF8String], &dst->sin_addr);

        if (ioctl(s, SIOCAIFADDR, &ifra) < 0) {
            TSLog(@"SIOCAIFADDR result: %s", strerror(errno));
        }

        struct ifreq ifr;
        memset(&ifr, 0, sizeof(ifr));
        strncpy(ifr.ifr_name, [self.interfaceName UTF8String], IFNAMSIZ - 1);
        ifr.ifr_mtu = 1420;
        ioctl(s, SIOCSIFMTU, &ifr);

        if (ioctl(s, SIOCGIFFLAGS, &ifr) == 0) {
            ifr.ifr_flags |= (IFF_UP | IFF_RUNNING);
            ioctl(s, SIOCSIFFLAGS, &ifr);
        }
        close(s);
        TSLog(@"Configured %@ (IP %@, MTU 1420, UP) via ioctl", self.interfaceName, ip);
    }
}

- (BOOL)setRoutesForSubnets:(NSArray *)subnets isExitNode:(BOOL)isExitNode error:(NSError **)error
{
    if (!self.isUp || !self.interfaceName.length) {
        if (error) *error = TSMakeError(-1, @"utun interface is not up");
        return NO;
    }

    const char *ifname = [self.interfaceName UTF8String];
    const char *gw = [self.assignedIP UTF8String] ?: "100.120.30.99";

    if (geteuid() != 0) {
        NSString *helper = [self helperPath];
        const char *helperCStr = [helper UTF8String];
        const char *exitStr = isExitNode ? "1" : "0";
        char * const argv[] = { (char *)"tstunhelper", (char *)"route", (char *)ifname, (char *)gw, (char *)exitStr, NULL };
        pid_t pid = 0;
        if (posix_spawn(&pid, helperCStr, NULL, NULL, argv, environ) == 0) {
            int status = 0;
            waitpid(pid, &status, 0);
        }
        return YES;
    }

    TSAddBSDRoute("100.64.0.0", "255.192.0.0", gw, ifname);

    if (isExitNode) {
        TSLog(@"Setting full tunnel exit-node routes on %@", self.interfaceName);
        TSAddBSDRoute("0.0.0.0", "128.0.0.0", gw, ifname);
        TSAddBSDRoute("128.0.0.0", "128.0.0.0", gw, ifname);
    }

    return YES;
}

- (void)teardown
{
    if (self.fd >= 0) {
        if (self.interfaceName.length && geteuid() == 0) {
            int s = socket(AF_INET, SOCK_DGRAM, 0);
            if (s >= 0) {
                struct ifreq ifr;
                memset(&ifr, 0, sizeof(ifr));
                strncpy(ifr.ifr_name, [self.interfaceName UTF8String], IFNAMSIZ - 1);
                if (ioctl(s, SIOCGIFFLAGS, &ifr) == 0) {
                    ifr.ifr_flags &= ~IFF_UP;
                    ioctl(s, SIOCSIFFLAGS, &ifr);
                }
                close(s);
            }
        }
        close(self.fd);
        self.fd = -1;
    }
    self.isUp = NO;
    self.interfaceName = nil;
}

- (ssize_t)readIPPacket:(uint8_t *)buffer maxLength:(size_t)maxLength
{
    if (self.fd < 0 || maxLength < 4) return -1;

    uint8_t raw[maxLength + 4];
    ssize_t n = read(self.fd, raw, sizeof(raw));
    if (n <= 4) return -1;

    size_t ip_len = n - 4;
    memcpy(buffer, raw + 4, ip_len);
    return ip_len;
}

- (ssize_t)writeIPPacket:(const uint8_t *)packet length:(size_t)length isIPv6:(BOOL)isIPv6
{
    if (self.fd < 0 || length == 0) return -1;

    uint8_t raw[length + 4];
    uint32_t af = htonl(isIPv6 ? AF_INET6 : AF_INET);
    memcpy(raw, &af, 4);
    memcpy(raw + 4, packet, length);

    return write(self.fd, raw, length + 4);
}

@end
