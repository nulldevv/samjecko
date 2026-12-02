// Uses real local sockets and production transfers; no device or external traffic.
#include "../src/PCSocketIO.h"
#include <assert.h>
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>

typedef struct {
    int fd;
    int listener;
    const uint8_t *expected;
    size_t length;
} Receiver;

static void *receive(void *argument)
{
    Receiver *r = argument;
    int fd = r->listener ? accept(r->fd, NULL, NULL) : r->fd;
    assert(fd >= 0);
    struct timespec delay = {0, 20000000};
    nanosleep(&delay, NULL); // Force the small send buffer to fill before draining.
    uint8_t *bytes = malloc(r->length);
    assert(bytes);
    ssize_t count = PCSocketReadToEOF(fd, bytes, r->length, 2000);
    assert(count == (ssize_t)r->length);
    assert(!memcmp(bytes, r->expected, r->length));
    free(bytes);
    close(fd);
    return NULL;
}

static void transfer_pair(uint8_t *bytes, size_t length)
{
    int pair[2];
    assert(!socketpair(AF_UNIX, SOCK_STREAM, 0, pair));
    int small = 1024;
    assert(!setsockopt(pair[0], SOL_SOCKET, SO_SNDBUF, &small, sizeof(small)));
    Receiver receiver = {pair[1], 0, bytes, length};
    pthread_t thread;
    assert(!pthread_create(&thread, NULL, receive, &receiver));
    assert(PCSocketSendAll(pair[0], bytes, length, 2000));
    close(pair[0]);
    assert(!pthread_join(thread, NULL));
}

static int bind_loopback(uint16_t *port)
{
    int fd = socket(AF_INET, SOCK_STREAM, 0);
    assert(fd >= 0);
    struct sockaddr_in address = {0};
    address.sin_family = AF_INET;
    address.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
    assert(!bind(fd, (struct sockaddr *)&address, sizeof(address)));
    socklen_t size = sizeof(address);
    assert(!getsockname(fd, (struct sockaddr *)&address, &size));
    *port = ntohs(address.sin_port);
    return fd;
}

static void *produce_upload(void *argument)
{
    Receiver *r = argument;
    assert(PCSocketSendAll(r->fd, r->expected, r->length, 2000));
    assert(PCSocketSendAll(r->fd, "NEXT", 4, 2000));
    close(r->fd);
    return NULL;
}

static void count_bytes(const void *bytes, size_t length, void *context)
{
    assert(bytes);
    *(size_t *)context += length;
}

static void stream_upload(uint8_t *bytes, size_t length)
{
    int client[2], upstream[2];
    assert(!socketpair(AF_UNIX, SOCK_STREAM, 0, client));
    assert(!socketpair(AF_UNIX, SOCK_STREAM, 0, upstream));
    Receiver producer = {client[0], 0, bytes, length};
    Receiver consumer = {upstream[1], 0, bytes, length};
    pthread_t sender, receiver;
    assert(!pthread_create(&sender, NULL, produce_upload, &producer));
    assert(!pthread_create(&receiver, NULL, receive, &consumer));
    uint64_t copied = 0;
    size_t observed = 0;
    assert(PCSocketCopyExactly(client[1], upstream[0], length, 2000, count_bytes, &observed, &copied));
    assert(copied == length && observed == length);
    close(upstream[0]);
    uint8_t next[4];
    assert(PCSocketReadToEOF(client[1], next, sizeof(next), 2000) == 4);
    assert(!memcmp(next, "NEXT", 4));
    close(client[1]);
    assert(!pthread_join(sender, NULL));
    assert(!pthread_join(receiver, NULL));

    assert(!socketpair(AF_UNIX, SOCK_STREAM, 0, client));
    assert(!socketpair(AF_UNIX, SOCK_STREAM, 0, upstream));
    assert(PCSocketSendAll(client[0], "12", 2, 100));
    close(client[0]);
    assert(!PCSocketCopyExactly(client[1], upstream[0], 4, 100, NULL, NULL, &copied));
    assert(errno == ECONNRESET && copied == 2);
    close(client[1]);close(upstream[0]);close(upstream[1]);
}

int main(void)
{
    uint8_t *bytes = malloc(PC_CAPTURE_MAX_BYTES);
    assert(bytes);
    for (size_t i = 0; i < PC_CAPTURE_MAX_BYTES; i++) bytes[i] = (uint8_t)(i * 31U);
    transfer_pair(bytes, 150000); // A real event can exceed the UDP ceiling.
    transfer_pair(bytes, PC_CAPTURE_MAX_BYTES); // Exact collector boundary plus EOF.
    stream_upload(bytes, PC_CAPTURE_MAX_BYTES); // Beyond the 256 KiB capture preview.

    uint16_t port;
    int listener = bind_loopback(&port);
    assert(!listen(listener, 1));
    Receiver receiver = {listener, 1, bytes, 150000};
    pthread_t thread;
    assert(!pthread_create(&thread, NULL, receive, &receiver));
    assert(PCSendCaptureTCP(bytes, receiver.length, port, 250));
    assert(!pthread_join(thread, NULL));
    close(listener);

    int pair[2];
    uint8_t small[4] = {0};
    assert(!socketpair(AF_UNIX, SOCK_STREAM, 0, pair));
    assert(PCSocketSendAll(pair[0], "12345", 5, 100));
    close(pair[0]);
    assert(PCSocketReadToEOF(pair[1], small, sizeof(small), 100) == -1 && errno == EMSGSIZE);
    close(pair[1]);

    assert(!socketpair(AF_UNIX, SOCK_STREAM, 0, pair));
    assert(PCSocketSendAll(pair[0], "{}", 2, 100));
    double started = PCSocketNowMS();
    // Even a valid JSON prefix must not be accepted until the sender closes.
    assert(PCSocketReadToEOF(pair[1], small, sizeof(small), 30) == -1 && errno == ETIMEDOUT);
    assert(PCSocketNowMS() - started < 1500);
    close(pair[0]); close(pair[1]);

    assert(!socketpair(AF_UNIX, SOCK_STREAM, 0, pair));
    close(pair[1]);
    assert(!PCSocketSendAll(pair[0], bytes, 1, 100)); // Must not kill the app with SIGPIPE.
    close(pair[0]);

    assert(!socketpair(AF_UNIX, SOCK_STREAM, 0, pair));
    int buffer = 1024;
    assert(!setsockopt(pair[0], SOL_SOCKET, SO_SNDBUF, &buffer, sizeof(buffer)));
    started = PCSocketNowMS();
    assert(!PCSocketSendAll(pair[0], bytes, PC_CAPTURE_MAX_BYTES, 30) && errno == ETIMEDOUT);
    assert(PCSocketNowMS() - started < 1500);
    close(pair[0]); close(pair[1]);

    int notListening = bind_loopback(&port);
    assert(!PCSendCaptureTCP(bytes, 10, port, 100));
    close(notListening);
    assert(!PCSendCaptureTCP(bytes, PC_CAPTURE_MAX_BYTES + 1, port, 100) && errno == EINVAL);
    assert(!PCSendCaptureTCP(bytes, 0, port, 100) && errno == EINVAL);
    assert(!PCSendCaptureTCP(bytes, 1, 0, 100) && errno == EINVAL);
    free(bytes);
    puts("PASS: full/partial writes, large loopback capture, capacity limits, EOF, closed peers and deadlines");
    return 0;
}
