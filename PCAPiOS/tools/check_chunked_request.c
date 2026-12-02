#include "../src/PCChunkedRequest.h"
#include <assert.h>
#include <stdio.h>
#include <stdlib.h>
#include <pthread.h>

typedef struct { const uint8_t *bytes; size_t length, seen; } Payload;
static void observe(const void *data, size_t length, void *context)
{
    Payload *payload = context;
    assert(length <= payload->length - payload->seen);
    assert(!memcmp(data, payload->bytes + payload->seen, length));
    payload->seen += length;
}

static void parser_cases(void)
{
    const char *wire = "3 ; sig=\"a;b\\\"x\"\r\nabc\r\n2\r\nde\r\n00;done\r\nX-Check: yes\r\n\r\n";
    size_t length = strlen(wire);
    char *withNext = malloc(length + 4);
    memcpy(withNext, wire, length); memcpy(withNext + length, "NEXT", 4);
    for (size_t fragment = 1; fragment <= length + 4; fragment++) {
        PCChunkedRequest parser = {0};
        Payload payload = {(const uint8_t *)"abcde", 5, 0};
        size_t offset = 0;
        while (offset < length + 4 && parser.state != PCChunkComplete) {
            size_t n = fragment < length + 4 - offset ? fragment : length + 4 - offset;
            size_t used;
            assert(PCChunkedConsume(&parser, (const uint8_t *)withNext + offset, n, observe, &payload, &used));
            assert(used > 0); offset += used;
        }
        assert(parser.state == PCChunkComplete && offset == length && payload.seen == 5);
    }
    free(withNext);
    for (size_t cut = 0; cut < length; cut++) {
        PCChunkedRequest parser = {0}; size_t used;
        assert(PCChunkedConsume(&parser, (const uint8_t *)wire, cut, NULL, NULL, &used));
        assert(parser.state != PCChunkComplete && used == cut);
    }
    const char *bad[] = {"\r\n", "+1\r\nx\r\n0\r\n\r\n", "0x1\r\nx\r\n0\r\n\r\n",
        "10000000000000000\r\n", "g\r\n", "1\r\nx!\n", "1\r\nx\r!",
        "0\n\n", "0\r\n bad: value\r\n\r\n", "0\r\nno-colon\r\n\r\n",
        "0;\r\n\r\n", "0;name=\r\n\r\n", "0;name=\"unterminated\r\n\r\n",
        "0;name=\"x\"junk\r\n\r\n", "0;name=\"\001\"\r\n\r\n"};
    for (size_t i = 0; i < sizeof(bad)/sizeof(*bad); i++) {
        PCChunkedRequest parser = {0}; size_t used;
        assert(!PCChunkedConsume(&parser, (const uint8_t *)bad[i], strlen(bad[i]), NULL, NULL, &used));
        assert(parser.state == PCChunkInvalid);
    }
    PCChunkedRequest huge = {0}; size_t used;
    assert(PCChunkedConsume(&huge, (const uint8_t *)"ffffffffffffffff\r\n", 18, NULL, NULL, &used));
    assert(huge.remaining == UINT64_MAX && huge.state == PCChunkPayload);
    char tooLong[8193]; memset(tooLong, '0', sizeof(tooLong));
    PCChunkedRequest header = {0};
    assert(!PCChunkedConsume(&header, (const uint8_t *)tooLong, sizeof(tooLong), NULL, NULL, &used));
    PCChunkedRequest trailers = {0};
    assert(PCChunkedConsume(&trailers, (const uint8_t *)"0\r\n", 3, NULL, NULL, &used));
    for (unsigned i = 0; i < 14000 && trailers.state != PCChunkInvalid; i++)
        PCChunkedConsume(&trailers, (const uint8_t *)"X:a\r\n", 5, NULL, NULL, &used);
    assert(trailers.state == PCChunkInvalid);

    uint64_t value;
    assert(PCRequestLength("0", &value) && value == 0);
    assert(PCRequestLength(" 12, 012\t", &value) && value == 12);
    assert(PCRequestLength("18446744073709551615", &value) && value == UINT64_MAX);
    const char *badLengths[] = {"", " ", "-1", "+1", "2x", "1,", "1,2", "1\r\n", "18446744073709551616"};
    for (size_t i = 0; i < sizeof(badLengths)/sizeof(*badLengths); i++) assert(!PCRequestLength(badLengths[i], &value));
}

typedef struct { int fd; const uint8_t *wire; size_t length; } Transfer;
static void *produce(void *context)
{
    Transfer *t = context;
    assert(PCSocketSendAll(t->fd, t->wire, t->length, 3000));
    assert(PCSocketSendAll(t->fd, "NEXT", 4, 3000));
    close(t->fd);
    return NULL;
}
static void *receive(void *context)
{
    Transfer *t = context;
    uint8_t *data = malloc(t->length); assert(data);
    assert(PCSocketReadToEOF(t->fd, data, t->length, 3000) == (ssize_t)t->length);
    assert(!memcmp(data, t->wire, t->length));
    free(data); close(t->fd);
    return NULL;
}
static void transfer(const uint8_t *wire, size_t length, size_t initial, const uint8_t *body, size_t bodyLength)
{
    int client[2], upstream[2];
    assert(!socketpair(AF_UNIX, SOCK_STREAM, 0, client));
    assert(!socketpair(AF_UNIX, SOCK_STREAM, 0, upstream));
    int small = 1024;
    assert(!setsockopt(upstream[0], SOL_SOCKET, SO_SNDBUF, &small, sizeof(small)));
    Transfer input = {client[0], wire + initial, length - initial};
    Transfer output = {upstream[1], wire, length};
    pthread_t producer, consumer;
    assert(!pthread_create(&producer, NULL, produce, &input));
    assert(!pthread_create(&consumer, NULL, receive, &output));
    Payload payload = {body, bodyLength, 0};
    uint64_t copied;
    assert(PCSocketCopyChunked(client[1], upstream[0], wire, initial, 3000, observe, &payload, &copied));
    assert(copied == length && payload.seen == bodyLength);
    close(upstream[0]);
    char next[4];
    assert(PCSocketReadToEOF(client[1], next, sizeof(next), 3000) == 4 && !memcmp(next, "NEXT", 4));
    close(client[1]);
    assert(!pthread_join(producer, NULL)); assert(!pthread_join(consumer, NULL));
}

int main(void)
{
    parser_cases();
    const char *small = "3\r\nabc\r\n0\r\nX-Test: value\r\n\r\n";
    for (size_t initial = 0; initial <= strlen(small); initial++)
        transfer((const uint8_t *)small, strlen(small), initial, (const uint8_t *)"abc", 3);
    size_t bodyLength = 512 * 1024;
    const char *start = "80000;size=large\r\n", *end = "\r\n0\r\n\r\n";
    size_t wireLength = strlen(start) + bodyLength + strlen(end);
    uint8_t *wire = malloc(wireLength); assert(wire);
    memcpy(wire, start, strlen(start));
    for (size_t i = 0; i < bodyLength; i++) wire[strlen(start)+i] = (uint8_t)(i*37);
    memcpy(wire + strlen(start) + bodyLength, end, strlen(end));
    transfer(wire, wireLength, 5, wire + strlen(start), bodyLength);
    free(wire);

    int input[2], output[2];
    assert(!socketpair(AF_UNIX, SOCK_STREAM, 0, input));
    assert(!socketpair(AF_UNIX, SOCK_STREAM, 0, output));
    assert(PCSocketSendAll(input[0], "5\r\nabc", 6, 100)); close(input[0]);
    uint64_t copied;
    assert(!PCSocketCopyChunked(input[1], output[0], NULL, 0, 100, NULL, NULL, &copied));
    assert(errno == ECONNRESET);
    close(input[1]); close(output[0]); close(output[1]);
    puts("PASS: chunked framing, all fragmentation/truncation boundaries, extensions, trailers, lengths and 512 KiB socket transfer");
    return 0;
}
