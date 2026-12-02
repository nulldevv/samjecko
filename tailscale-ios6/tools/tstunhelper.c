/*
 * tstunhelper - Setuid root helper for opening Darwin kernel utun interfaces
 * and configuring BSD routing tables on jailbroken iOS 5-17 when the main UI
 * process runs as mobile (uid 501).
 *
 * Passes the opened utun file descriptor back to the parent process over
 * STDOUT_FILENO (AF_UNIX socketpair) via SCM_RIGHTS.
 */
#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>
#include <string.h>
#include <unistd.h>
#include <fcntl.h>
#include <errno.h>
#include <sys/types.h>
#include <sys/socket.h>
#include <sys/ioctl.h>
#include <sys/uio.h>
#include <net/if.h>
#include <netinet/in.h>
#include <arpa/inet.h>

#include <signal.h>
#include <sys/select.h>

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
#ifndef SIOCDIFADDR
#define SIOCDIFADDR _IOW('i', 25, struct ifreq)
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

static int add_bsd_route(const char *net_ip, const char *netmask_ip, const char *gateway_ip, const char *ifname)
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

static int add_alias(const char *ifname, const char *ip)
{
    int s = socket(AF_INET, SOCK_DGRAM, 0);
    if (s < 0) return -1;

    struct ts_in_aliasreq ifra;
    memset(&ifra, 0, sizeof(ifra));
    strncpy(ifra.ifra_name, ifname, IFNAMSIZ - 1);

    ifra.ifra_addr.sin_len = sizeof(struct sockaddr_in);
    ifra.ifra_addr.sin_family = AF_INET;
    inet_pton(AF_INET, ip, &ifra.ifra_addr.sin_addr);

    ifra.ifra_broadaddr.sin_len = sizeof(struct sockaddr_in);
    ifra.ifra_broadaddr.sin_family = AF_INET;
    inet_pton(AF_INET, ip, &ifra.ifra_broadaddr.sin_addr);

    ifra.ifra_mask.sin_len = sizeof(struct sockaddr_in);
    ifra.ifra_mask.sin_family = AF_INET;
    inet_pton(AF_INET, "255.255.255.255", &ifra.ifra_mask.sin_addr);

    int ret = ioctl(s, SIOCAIFADDR, &ifra);
    close(s);
    return ret;
}

static void pump_sockets(int fd1, int fd2)
{
    fd_set fds;
    char buf[16384];

    while (1) {
        FD_ZERO(&fds);
        FD_SET(fd1, &fds);
        FD_SET(fd2, &fds);
        int maxfd = (fd1 > fd2) ? fd1 : fd2;

        int r = select(maxfd + 1, &fds, NULL, NULL, NULL);
        if (r <= 0) break;

        if (FD_ISSET(fd1, &fds)) {
            ssize_t n = recv(fd1, buf, sizeof(buf), 0);
            if (n <= 0) break;
            if (send(fd2, buf, n, 0) <= 0) break;
        }

        if (FD_ISSET(fd2, &fds)) {
            ssize_t n = recv(fd2, buf, sizeof(buf), 0);
            if (n <= 0) break;
            if (send(fd1, buf, n, 0) <= 0) break;
        }
    }
}

static void run_proxy_daemon(const char *ts_ip, const char *lan_ip)
{
    static const int ports[] = { 80, 443, 22, 135, 445, 3389, 8080, 8123, 9000, 32400 };
    int nports = sizeof(ports) / sizeof(ports[0]);
    int listen_fds[10];
    int valid_count = 0;

    add_alias("lo0", ts_ip);

    for (int i = 0; i < nports; i++) {
        int s = socket(AF_INET, SOCK_STREAM, 0);
        if (s < 0) continue;

        int opt = 1;
        setsockopt(s, SOL_SOCKET, SO_REUSEADDR, &opt, sizeof(opt));

        struct sockaddr_in sin;
        memset(&sin, 0, sizeof(sin));
        sin.sin_len = sizeof(sin);
        sin.sin_family = AF_INET;
        inet_pton(AF_INET, ts_ip, &sin.sin_addr);
        sin.sin_port = htons(ports[i]);

        if (bind(s, (struct sockaddr *)&sin, sizeof(sin)) < 0) {
            close(s);
            continue;
        }

        if (listen(s, 16) < 0) {
            close(s);
            continue;
        }

        listen_fds[valid_count++] = s;
    }

    if (valid_count == 0) return;

    pid_t p = fork();
    if (p > 0) return; // parent returns immediately to caller
    if (p < 0) return;

    setsid();
    signal(SIGCHLD, SIG_IGN);

    while (1) {
        fd_set fds;
        FD_ZERO(&fds);
        int maxfd = -1;

        for (int i = 0; i < valid_count; i++) {
            FD_SET(listen_fds[i], &fds);
            if (listen_fds[i] > maxfd) maxfd = listen_fds[i];
        }

        int r = select(maxfd + 1, &fds, NULL, NULL, NULL);
        if (r <= 0) continue;

        for (int i = 0; i < valid_count; i++) {
            if (FD_ISSET(listen_fds[i], &fds)) {
                struct sockaddr_in caddr;
                socklen_t clen = sizeof(caddr);
                int cfd = accept(listen_fds[i], (struct sockaddr *)&caddr, &clen);
                if (cfd < 0) continue;

                struct sockaddr_in saddr;
                socklen_t slen = sizeof(saddr);
                getsockname(listen_fds[i], (struct sockaddr *)&saddr, &slen);
                int target_port = ntohs(saddr.sin_port);

                pid_t worker = fork();
                if (worker == 0) {
                    for (int j = 0; j < valid_count; j++) close(listen_fds[j]);

                    int rfd = socket(AF_INET, SOCK_STREAM, 0);
                    if (rfd >= 0) {
                        struct sockaddr_in raddr;
                        memset(&raddr, 0, sizeof(raddr));
                        raddr.sin_len = sizeof(raddr);
                        raddr.sin_family = AF_INET;
                        inet_pton(AF_INET, lan_ip, &raddr.sin_addr);
                        raddr.sin_port = htons(target_port);

                        struct timeval tv;
                        tv.tv_sec = 4;
                        tv.tv_usec = 0;
                        setsockopt(rfd, SOL_SOCKET, SO_RCVTIMEO, &tv, sizeof(tv));
                        setsockopt(rfd, SOL_SOCKET, SO_SNDTIMEO, &tv, sizeof(tv));

                        if (connect(rfd, (struct sockaddr *)&raddr, sizeof(raddr)) == 0) {
                            pump_sockets(cfd, rfd);
                        }
                        close(rfd);
                    }
                    close(cfd);
                    exit(0);
                }
                close(cfd);
            }
        }
    }
}

static void configure_interface(const char *ifname, const char *ip)
{
    int s = socket(AF_INET, SOCK_DGRAM, 0);
    if (s < 0) return;

    struct ts_in_aliasreq ifra;
    memset(&ifra, 0, sizeof(ifra));
    strncpy(ifra.ifra_name, ifname, IFNAMSIZ - 1);

    ifra.ifra_addr.sin_len = sizeof(struct sockaddr_in);
    ifra.ifra_addr.sin_family = AF_INET;
    inet_pton(AF_INET, ip, &ifra.ifra_addr.sin_addr);

    ifra.ifra_broadaddr.sin_len = sizeof(struct sockaddr_in);
    ifra.ifra_broadaddr.sin_family = AF_INET;
    inet_pton(AF_INET, ip, &ifra.ifra_broadaddr.sin_addr);

    ifra.ifra_mask.sin_len = sizeof(struct sockaddr_in);
    ifra.ifra_mask.sin_family = AF_INET;
    inet_pton(AF_INET, "255.192.0.0", &ifra.ifra_mask.sin_addr);

    ioctl(s, SIOCAIFADDR, &ifra);

    struct ifreq ifr;
    memset(&ifr, 0, sizeof(ifr));
    strncpy(ifr.ifr_name, ifname, IFNAMSIZ - 1);
    ifr.ifr_mtu = 1420;
    ioctl(s, SIOCSIFMTU, &ifr);

    if (ioctl(s, SIOCGIFFLAGS, &ifr) == 0) {
        ifr.ifr_flags |= (IFF_UP | IFF_RUNNING);
        ioctl(s, SIOCSIFFLAGS, &ifr);
    }
    close(s);

    add_bsd_route("100.64.0.0", "255.192.0.0", ip, ifname);
}

static int send_fd_and_ifname(int sock_out, int fd_to_send, const char *ifname)
{
    struct msghdr msg;
    struct iovec iov[1];
    char buf[IFNAMSIZ];
    memset(buf, 0, sizeof(buf));
    strncpy(buf, ifname, IFNAMSIZ - 1);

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

    struct cmsghdr *cmptr = CMSG_FIRSTHDR(&msg);
    cmptr->cmsg_len   = CMSG_LEN(sizeof(int));
    cmptr->cmsg_level = SOL_SOCKET;
    cmptr->cmsg_type  = SCM_RIGHTS;
    *((int *)CMSG_DATA(cmptr)) = fd_to_send;

    return (sendmsg(sock_out, &msg, 0) >= 0) ? 0 : -1;
}

int main(int argc, char *argv[])
{
    setuid(0);
    setgid(0);

    if (argc < 2) {
        fprintf(stderr, "Usage: tstunhelper <open|route|down> [args...]\n");
        return 1;
    }

    if (strcmp(argv[1], "open") == 0) {
        const char *ip = (argc >= 3) ? argv[2] : "100.120.30.99";

        int sock = socket(PF_SYSTEM, SOCK_DGRAM, SYSPROTO_CONTROL);
        if (sock < 0) return 2;

        struct ctl_info ctl;
        memset(&ctl, 0, sizeof(ctl));
        strncpy(ctl.ctl_name, UTUN_CONTROL_NAME, sizeof(ctl.ctl_name));
        if (ioctl(sock, CTLIOCGINFO, &ctl) < 0) {
            close(sock);
            return 3;
        }

        struct sockaddr_ctl sc;
        memset(&sc, 0, sizeof(sc));
        sc.sc_len     = sizeof(sc);
        sc.sc_family  = AF_SYSTEM;
        sc.ss_sysaddr = AF_SYS_CONTROL;
        sc.sc_id      = ctl.ctl_id;
        sc.sc_unit    = 0;

        if (connect(sock, (struct sockaddr *)&sc, sizeof(sc)) < 0) {
            close(sock);
            return 4;
        }

        char ifname[IFNAMSIZ] = {0};
        socklen_t ifname_len = sizeof(ifname);
        if (getsockopt(sock, SYSPROTO_CONTROL, UTUN_OPT_IFNAME, ifname, &ifname_len) < 0) {
            close(sock);
            return 5;
        }

        configure_interface(ifname, ip);

        if (send_fd_and_ifname(STDOUT_FILENO, sock, ifname) < 0) {
            close(sock);
            return 6;
        }
        close(sock);
        return 0;
    } else if (strcmp(argv[1], "route") == 0 && argc >= 4) {
        const char *ifname = argv[2];
        const char *ip     = argv[3];
        int is_exit        = (argc >= 5) ? atoi(argv[4]) : 0;

        add_bsd_route("100.64.0.0", "255.192.0.0", ip, ifname);
        if (is_exit) {
            add_bsd_route("0.0.0.0", "128.0.0.0", ip, ifname);
            add_bsd_route("128.0.0.0", "128.0.0.0", ip, ifname);
        }
        return 0;
    } else if (strcmp(argv[1], "down") == 0 && argc >= 3) {
        const char *ifname = argv[2];
        int s = socket(AF_INET, SOCK_DGRAM, 0);
        if (s >= 0) {
            struct ifreq ifr;
            memset(&ifr, 0, sizeof(ifr));
            strncpy(ifr.ifr_name, ifname, IFNAMSIZ - 1);
            if (ioctl(s, SIOCGIFFLAGS, &ifr) == 0) {
                ifr.ifr_flags &= ~IFF_UP;
                ioctl(s, SIOCSIFFLAGS, &ifr);
            }
            close(s);
        }
        return 0;
    } else if (strcmp(argv[1], "proxy") == 0 && argc >= 4) {
        const char *ts_ip  = argv[2];
        const char *lan_ip = argv[3];
        run_proxy_daemon(ts_ip, lan_ip);
        return 0;
    } else if (strcmp(argv[1], "alias") == 0 && argc >= 4) {
        const char *ifname = argv[2];
        const char *ip     = argv[3];
        return add_alias(ifname, ip);
    }

    return 1;
}
