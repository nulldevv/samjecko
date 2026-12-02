// Validate a CDN response before appending encrypted bytes at a known offset.
// This intentionally requires a known complete length: the audio buffer is bounded.
#ifndef S6_AUDIO_RANGE_H
#define S6_AUDIO_RANGE_H
#include <stddef.h>

static inline void S6AudioSkipSpace(const char **p)
{
    while (**p == ' ' || **p == '\t') (*p)++;
}

static inline int S6AudioReadSize(const char **p, size_t limit, size_t *value)
{
    const char *at = *p;
    size_t n = 0;
    if (*at < '0' || *at > '9') return 0;
    do {
        unsigned digit = (unsigned)(*at - '0');
        if (digit > limit || n > (limit - digit) / 10) return 0;
        n = n * 10 + digit;
        at++;
    } while (*at >= '0' && *at <= '9');
    *p = at;*value = n;
    return 1;
}

static inline int S6AudioResponseRange(int status, const char *contentRange, const char *contentLength,
                                      size_t offset, size_t existingTotal, size_t maxTotal,
                                      size_t *totalOut, size_t *responseBytesOut)
{
    size_t total = 0, responseBytes = 0;
    if (!maxTotal || offset >= maxTotal) return 0;
    if (status == 206) {
        const char *p = contentRange;
        const char *unit = "bytes";
        size_t first = 0, last = 0;
        if (!p) return 0;
        S6AudioSkipSpace(&p);
        for (unsigned i = 0; i < 5; i++) {
            char c = *p;
            if (c >= 'A' && c <= 'Z') c = (char)(c + ('a' - 'A'));
            if (c != unit[i]) return 0;
            p++;
        }
        if (*p != ' ' && *p != '\t') return 0;
        S6AudioSkipSpace(&p);
        if (!S6AudioReadSize(&p, maxTotal, &first) || *p++ != '-' ||
            !S6AudioReadSize(&p, maxTotal, &last) || *p++ != '/' ||
            !S6AudioReadSize(&p, maxTotal, &total)) return 0;
        S6AudioSkipSpace(&p);
        if (*p || !total || first != offset || first > last || last >= total) return 0;
        responseBytes = last - first + 1;
    } else if (status == 200 && offset == 0) {
        // A full response must start at zero; never append it to a resumed file.
        if (!contentLength || !*contentLength) return 0;
    } else return 0;

    if (contentLength && *contentLength) {
        const char *p = contentLength;
        size_t length = 0;
        S6AudioSkipSpace(&p);
        if (!S6AudioReadSize(&p, maxTotal, &length)) return 0;
        S6AudioSkipSpace(&p);
        if (*p || !length) return 0;
        if (status == 206 && length != responseBytes) return 0;
        if (status == 200) total = responseBytes = length;
    }
    if (!total || (existingTotal && existingTotal != total)) return 0;
    if (totalOut) *totalOut = total;
    if (responseBytesOut) *responseBytesOut = responseBytes;
    return 1;
}
#endif
