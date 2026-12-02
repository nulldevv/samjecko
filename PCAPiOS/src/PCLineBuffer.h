// Bounded incremental JSONL framing. A partial line survives between reads;
// an oversized line is discarded through its newline, never parsed as a tail.
#ifndef PC_LINE_BUFFER_H
#define PC_LINE_BUFFER_H
#include <stddef.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <sys/types.h>

typedef struct {
    uint8_t *bytes;
    size_t length, capacity, limit;
    int skipping;
} PCLineBuffer;
typedef void (*PCLineCallback)(const void *, size_t, void *);

static inline void PCLineBufferReset(PCLineBuffer *p, int skipPartial)
{
    free(p->bytes);
    p->bytes = NULL; p->length = 0; p->capacity = 0; p->skipping = skipPartial;
}

static inline int PCLineStartsMidway(int fd, off_t offset)
{
    uint8_t previous;
    return offset > 0 && (pread(fd, &previous, 1, offset - 1) != 1 || previous != '\n');
}

static inline int PCLineBufferFeed(PCLineBuffer *p, const void *input, size_t count,
                                   PCLineCallback callback, void *context, size_t *consumed)
{
    const uint8_t *bytes = input;
    size_t offset = 0;
    while (offset < count) {
        const uint8_t *newline = memchr(bytes + offset, '\n', count - offset);
        size_t segment = newline ? (size_t)(newline - bytes - offset) : count - offset;
        if (!p->skipping) {
            if (segment > p->limit - p->length) {
                PCLineBufferReset(p, 1);
            } else {
                size_t needed = p->length + segment;
                if (needed > p->capacity) {
                    size_t capacity = p->capacity ? p->capacity : 4096;
                    if (capacity > p->limit) capacity = p->limit;
                    while (capacity < needed) capacity = capacity > p->limit / 2 ? p->limit : capacity * 2;
                    uint8_t *grown = realloc(p->bytes, capacity);
                    if (!grown) { *consumed = offset; return 0; }
                    p->bytes = grown; p->capacity = capacity;
                }
                if (segment) memcpy(p->bytes + p->length, bytes + offset, segment);
                p->length += segment;
            }
        }
        offset += segment;
        if (newline) {
            offset++;
            if (!p->skipping && p->length && callback) callback(p->bytes, p->length, context);
            p->length = 0; p->skipping = 0;
        }
    }
    *consumed = offset;
    return 1;
}
#endif
