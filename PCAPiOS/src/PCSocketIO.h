// Bounded, complete socket transfers shared by the capture hook and collector.
#ifndef PC_SOCKET_IO_H
#define PC_SOCKET_IO_H
#include <stdint.h>
#include <stddef.h>
#include <errno.h>
#include <limits.h>
#include <string.h>
#include <unistd.h>
#include <fcntl.h>
#include <poll.h>
#include <sys/socket.h>
#include <netinet/in.h>
#if defined(__APPLE__)
#include <mach/mach_time.h>
#else
#include <time.h>
#endif

#define PC_CAPTURE_MAX_BYTES (512U * 1024U)

static inline double PCSocketNowMS(void)
{
#if defined(__APPLE__)
    mach_timebase_info_data_t scale;
    mach_timebase_info(&scale);
    return (double)mach_absolute_time() * scale.numer / scale.denom / 1000000.0;
#else
    struct timespec time;
    clock_gettime(CLOCK_MONOTONIC, &time);
    return time.tv_sec * 1000.0 + time.tv_nsec / 1000000.0;
#endif
}

static inline int PCSocketWait(int fd, short events, double deadline)
{
    for (;;) {
        double remaining = deadline - PCSocketNowMS();
        if (remaining <= 0) { errno = ETIMEDOUT; return 0; }
        int timeout = remaining >= INT_MAX ? INT_MAX : (int)remaining + 1;
        struct pollfd pfd = {fd, events, 0};
        int result = poll(&pfd, 1, timeout);
        if (result < 0 && errno == EINTR) continue;
        if (!result) { errno = ETIMEDOUT; return 0; }
        if (result < 0) return 0;
        if (pfd.revents & POLLNVAL) { errno = EBADF; return 0; }
        // Let send/recv report errors and let recv drain bytes before EOF.
        if (pfd.revents & (events | POLLHUP | POLLERR)) return 1;
    }
}

static inline int PCSocketSendAllUntil(int fd, const void *data, size_t length, double deadline)
{
    const uint8_t *bytes = (const uint8_t *)data;
    int flags = MSG_DONTWAIT;
#ifdef MSG_NOSIGNAL
    flags |= MSG_NOSIGNAL;
#endif
#ifdef SO_NOSIGPIPE
    int one = 1;
    setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &one, sizeof(one));
#endif
    while (length) {
        if (PCSocketNowMS() >= deadline) { errno = ETIMEDOUT; return 0; }
        ssize_t sent = send(fd, bytes, length, flags);
        if (sent > 0) { bytes += sent; length -= (size_t)sent; continue; }
        if (!sent) { errno = EPIPE; return 0; }
        if (errno == EINTR) continue;
        if ((errno == EAGAIN || errno == EWOULDBLOCK) && PCSocketWait(fd, POLLOUT, deadline)) continue;
        return 0;
    }
    return 1;
}

static inline int PCSocketSendAll(int fd, const void *data, size_t length, unsigned timeoutMS)
{
    return PCSocketSendAllUntil(fd, data, length, PCSocketNowMS() + timeoutMS);
}

typedef void (*PCSocketBytesObserver)(const void *, size_t, void *);

// Forward a Content-Length body without holding the whole upload in memory
// or consuming bytes belonging to a later request on the client connection.
static inline int PCSocketCopyExactly(int input, int output, uint64_t length, unsigned timeoutMS,
                                      PCSocketBytesObserver observer, void *context, uint64_t *copied)
{
    uint8_t buffer[8192];
    uint64_t total = 0;
    double deadline = PCSocketNowMS() + timeoutMS;
    if (copied) *copied = 0;
    while (total < length) {
        if (!PCSocketWait(input, POLLIN, deadline)) return 0;
        size_t wanted = length - total > sizeof(buffer) ? sizeof(buffer) : (size_t)(length - total);
        ssize_t count = recv(input, buffer, wanted, MSG_DONTWAIT);
        if (!count) { errno = ECONNRESET; return 0; }
        if (count < 0) {
            if (errno == EINTR || errno == EAGAIN || errno == EWOULDBLOCK) continue;
            return 0;
        }
        if (!PCSocketSendAll(output, buffer, (size_t)count, timeoutMS)) return 0;
        total += (size_t)count;
        if (copied) *copied = total;
        if (observer) observer(buffer, (size_t)count, context);
        deadline = PCSocketNowMS() + timeoutMS;
    }
    return 1;
}

static inline ssize_t PCSocketReadToEOF(int fd, void *data, size_t capacity, unsigned timeoutMS)
{
    uint8_t *bytes = (uint8_t *)data;
    size_t used = 0;
    double deadline = PCSocketNowMS() + timeoutMS;
    for (;;) {
        if (!PCSocketWait(fd, POLLIN, deadline)) return -1;
        uint8_t overflow;
        ssize_t count = recv(fd, used < capacity ? bytes + used : &overflow,
                             used < capacity ? capacity - used : 1, MSG_DONTWAIT);
        if (!count) return (ssize_t)used;
        if (count < 0) {
            if (errno == EINTR || errno == EAGAIN || errno == EWOULDBLOCK) continue;
            return -1;
        }
        if (used == capacity) { errno = EMSGSIZE; return -1; }
        used += (size_t)count;
    }
}

static inline int PCSendCaptureTCP(const void *bytes, size_t length, uint16_t port, unsigned timeoutMS)
{
    if (!length || length > PC_CAPTURE_MAX_BYTES || !port) { errno = EINVAL; return 0; }
    int fd = socket(AF_INET, SOCK_STREAM, IPPROTO_TCP);
    if (fd < 0) return 0;
    double deadline = PCSocketNowMS() + timeoutMS;
    int flags = fcntl(fd, F_GETFL, 0);
    int ok = flags >= 0 && fcntl(fd, F_SETFL, flags | O_NONBLOCK) == 0;
    struct sockaddr_in address;
    memset(&address, 0, sizeof(address));
    address.sin_family = AF_INET;
    address.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
    address.sin_port = htons(port);
    if (ok && connect(fd, (struct sockaddr *)&address, sizeof(address)) != 0) {
        ok = (errno == EINPROGRESS || errno == EINTR) && PCSocketWait(fd, POLLOUT, deadline);
        if (ok) {
            int error = 0;
            socklen_t size = sizeof(error);
            ok = getsockopt(fd, SOL_SOCKET, SO_ERROR, &error, &size) == 0;
            if (ok && error) { errno = error; ok = 0; }
        }
    }
    if (ok) ok = PCSocketSendAllUntil(fd, bytes, length, deadline);
    int savedError = errno;
    close(fd); // EOF delimits one complete collector message.
    errno = savedError;
    return ok;
}
#endif
