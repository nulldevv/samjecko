// Incremental HTTP request framing (RFC 9112, sections 6.3 and 7.1).
// https://www.rfc-editor.org/rfc/rfc9112.html
#ifndef PC_CHUNKED_REQUEST_H
#define PC_CHUNKED_REQUEST_H
#include "PCSocketIO.h"

static inline int PCRequestLength(const char *text, uint64_t *result)
{
    if (!text) return 0;
    uint64_t first = 0;
    unsigned values = 0;
    for (;;) {
        while (*text == ' ' || *text == '\t') text++;
        uint64_t value = 0;
        unsigned digits = 0;
        while (*text >= '0' && *text <= '9') {
            unsigned digit = (unsigned)(*text++ - '0');
            if (value > (UINT64_MAX - digit) / 10) return 0;
            value = value * 10 + digit;
            digits++;
        }
        if (!digits || (values && value != first)) return 0;
        first = value; values++;
        while (*text == ' ' || *text == '\t') text++;
        if (!*text) { *result = first; return 1; }
        if (*text++ != ',') return 0;
    }
}

enum { PCChunkSize, PCChunkPayload, PCChunkCR, PCChunkLF, PCChunkTrailers, PCChunkComplete, PCChunkInvalid };
typedef struct {
    unsigned state;
    uint64_t remaining;
    size_t lineLength, trailerBytes;
    int lineCR;
    unsigned char line[8192];
} PCChunkedRequest;

static inline int PCChunkToken(unsigned char c)
{
    return (c >= '0' && c <= '9') || (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') ||
        (c && strchr("!#$%&'*+-.^_`|~", c) != NULL);
}

static inline int PCChunkSizeValue(const unsigned char *line, size_t length, uint64_t *result)
{
    size_t i = 0;
    uint64_t value = 0;
    while (i < length) {
        unsigned char c = line[i];
        unsigned digit = c >= '0' && c <= '9' ? c - '0' : c >= 'a' && c <= 'f' ? c - 'a' + 10 : c >= 'A' && c <= 'F' ? c - 'A' + 10 : 16;
        if (digit == 16) break;
        if (value > (UINT64_MAX - digit) / 16) return 0;
        value = value * 16 + digit; i++;
    }
    if (!i) return 0;
    while (i < length) {
        while (i < length && (line[i] == ' ' || line[i] == '\t')) i++;
        if (i == length || line[i++] != ';') return 0;
        while (i < length && (line[i] == ' ' || line[i] == '\t')) i++;
        size_t start = i;
        while (i < length && PCChunkToken(line[i])) i++;
        if (i == start) return 0;
        size_t endName = i;
        while (i < length && (line[i] == ' ' || line[i] == '\t')) i++;
        if (i < length && line[i] == '=') {
            i++;
            while (i < length && (line[i] == ' ' || line[i] == '\t')) i++;
            if (i < length && line[i] == '"') {
                i++;
                int closed = 0;
                while (i < length) {
                    unsigned char c = line[i++];
                    if (c == '"') { closed = 1; break; }
                    if (c == '\\') {
                        if (i == length) return 0;
                        c = line[i++];
                    }
                    if ((c < 32 && c != '\t') || c == 127) return 0;
                }
                if (!closed) return 0;
            } else {
                start = i;
                while (i < length && PCChunkToken(line[i])) i++;
                if (start == i) return 0;
            }
        } else {
            i = endName; // Whitespace is valid only before the next extension.
        }
    }
    *result = value;
    return 1;
}

static inline int PCChunkTrailerValid(const unsigned char *line, size_t length)
{
    size_t i = 0;
    while (i < length && PCChunkToken(line[i])) i++;
    if (!i || i == length || line[i++] != ':') return 0;
    while (i < length) {
        unsigned char c = line[i++];
        if ((c < 32 && c != '\t') || c == 127) return 0;
    }
    return 1;
}

// Stop exactly at the final empty trailer line. The observer receives payload
// bytes, while the caller forwards the original wire framing unchanged.
static inline int PCChunkedConsume(PCChunkedRequest *p, const uint8_t *bytes, size_t length,
                                    PCSocketBytesObserver observer, void *context, size_t *used)
{
    size_t i = 0;
    while (i < length && p->state < PCChunkComplete) {
        if (p->state == PCChunkPayload) {
            size_t count = p->remaining < length - i ? (size_t)p->remaining : length - i;
            if (observer) observer(bytes + i, count, context);
            i += count; p->remaining -= count;
            if (!p->remaining) p->state = PCChunkCR;
            continue;
        }
        unsigned char c = bytes[i++];
        if (p->state == PCChunkCR) {
            p->state = c == '\r' ? PCChunkLF : PCChunkInvalid;
        } else if (p->state == PCChunkLF) {
            p->state = c == '\n' ? PCChunkSize : PCChunkInvalid;
        } else {
            if (p->state == PCChunkTrailers && ++p->trailerBytes > 65536) { p->state = PCChunkInvalid; break; }
            if (p->lineCR) {
                if (c != '\n') { p->state = PCChunkInvalid; break; }
                if (p->state == PCChunkSize) {
                    if (!PCChunkSizeValue(p->line, p->lineLength, &p->remaining)) { p->state = PCChunkInvalid; break; }
                    p->state = p->remaining ? PCChunkPayload : PCChunkTrailers;
                } else if (!p->lineLength) {
                    p->state = PCChunkComplete;
                } else if (!PCChunkTrailerValid(p->line, p->lineLength)) {
                    p->state = PCChunkInvalid;
                }
                p->lineCR = 0; p->lineLength = 0;
            } else if (c == '\r') {
                p->lineCR = 1;
            } else if (c == '\n' || !c || p->lineLength == sizeof(p->line)) {
                p->state = PCChunkInvalid;
            } else {
                p->line[p->lineLength++] = c;
            }
        }
    }
    *used = i;
    if (p->state == PCChunkInvalid) { errno = EPROTO; return 0; }
    return 1;
}

static inline int PCSocketCopyChunked(int input, int output, const void *initial, size_t initialLength,
                                      unsigned timeoutMS, PCSocketBytesObserver observer, void *context,
                                      uint64_t *copied)
{
    PCChunkedRequest parser = {0};
    uint8_t buffer[8192];
    size_t used = 0;
    *copied = 0;
    if (!PCChunkedConsume(&parser, initial, initialLength, observer, context, &used) ||
        !PCSocketSendAll(output, initial, used, timeoutMS)) return 0;
    *copied = used;
    double deadline = PCSocketNowMS() + timeoutMS;
    while (parser.state != PCChunkComplete) {
        if (!PCSocketWait(input, POLLIN, deadline)) return 0;
        ssize_t count = recv(input, buffer, sizeof(buffer), MSG_PEEK | MSG_DONTWAIT);
        if (!count) { errno = ECONNRESET; return 0; }
        if (count < 0) {
            if (errno == EINTR || errno == EAGAIN || errno == EWOULDBLOCK) continue;
            return 0;
        }
        PCChunkedRequest preview = parser;
        if (!PCChunkedConsume(&preview, buffer, (size_t)count, NULL, NULL, &used)) return 0;
        // Don't consume a pipelined request that follows the last chunk.
        count = recv(input, buffer, used, MSG_DONTWAIT);
        if (count < 0 && (errno == EINTR || errno == EAGAIN || errno == EWOULDBLOCK)) continue;
        if (count <= 0) { errno = ECONNRESET; return 0; }
        if (!PCChunkedConsume(&parser, buffer, (size_t)count, observer, context, &used) ||
            !PCSocketSendAll(output, buffer, used, timeoutMS)) return 0;
        *copied += used;
        deadline = PCSocketNowMS() + timeoutMS;
    }
    return 1;
}
#endif
