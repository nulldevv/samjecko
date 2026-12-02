#include "../src/Audio/S6AudioRange.h"
#include <assert.h>
#include <stdio.h>
#include <string.h>

int main(void)
{
    const size_t maximum = 64u * 1024u * 1024u;
    struct Case { int status; const char *range, *length; size_t offset, existing; int ok; size_t bytes; } cases[] = {
        {200, NULL, "1000", 0, 0, 1, 1000},
        {206, "bytes 400-999/1000", "600", 400, 1000, 1, 600},
        {206, "bytes 400-599/1000", "200", 400, 1000, 1, 200},
        {206, "bytes 400-999/1000", NULL, 400, 1000, 1, 600},
        {206, " Bytes 0-999/1000 ", " 1000 ", 0, 0, 1, 1000},
        {206, "bytes 0-599/1000", "600", 400, 1000, 0, 0},
        {206, "bytes 401-999/1000", "599", 400, 1000, 0, 0},
        {206, "bytes 400-1099/1100", "700", 400, 1000, 0, 0},
        {206, "bytes 400-999/1000", "599", 400, 1000, 0, 0},
        {206, "bytes 400-1000/1000", "601", 400, 1000, 0, 0},
        {206, "bytes 400-300/1000", NULL, 400, 1000, 0, 0},
        {206, "bytes */1000", "600", 400, 1000, 0, 0},
        {206, "bytes 400-999/*", "600", 400, 1000, 0, 0},
        {206, "bytes 400-999/1000garbage", NULL, 400, 1000, 0, 0},
        {206, NULL, "600", 400, 1000, 0, 0},
        {206, "bytes 400-999/999999999999999999999999", NULL, 400, 1000, 0, 0},
        {200, NULL, "999999999999999999999999", 0, 0, 0, 0},
        {200, NULL, "67108865", 0, 0, 0, 0},
        {200, NULL, "1000", 400, 1000, 0, 0},
        {200, NULL, "0", 0, 0, 0, 0},
        {200, NULL, "-1", 0, 0, 0, 0},
        {200, NULL, NULL, 0, 0, 0, 0},
        {200, NULL, "1000junk", 0, 0, 0, 0},
        {200, NULL, "1000", 0, 999, 0, 0},
        {404, "bytes 0-999/1000", "1000", 0, 0, 0, 0},
    };
    for (size_t i = 0; i < sizeof(cases)/sizeof(cases[0]); i++) {
        struct Case c = cases[i];size_t total = 42, length = 43;
        int ok = S6AudioResponseRange(c.status,c.range,c.length,c.offset,c.existing,maximum,&total,&length);
        if (ok != c.ok) { fprintf(stderr,"case %lu failed\n",(unsigned long)i);return 1; }
        if (ok) { assert(total == 1000);assert(length == c.bytes); }
        else { assert(total == 42);assert(length == 43); }
    }
    // Every truncation of a valid range must fail without reading past its end.
    const char *valid = "bytes 400-999/1000";
    for (size_t n = 0; n < strlen(valid); n++) {
        char range[64];memcpy(range,valid,n);range[n]=0;
        assert(!S6AudioResponseRange(206,range,"600",400,1000,maximum,NULL,NULL));
    }
    puts("25 audio response cases and all header truncations passed");
    return 0;
}
