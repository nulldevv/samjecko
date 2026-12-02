#include "../src/PCLineBuffer.h"
#include <assert.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

typedef struct {
    const char **expected;
    size_t count;
    size_t seen;
} LineExpectation;

static void record_line(const void *data, size_t length, void *context)
{
    LineExpectation *exp = context;
    assert(exp->seen < exp->count);
    size_t want = strlen(exp->expected[exp->seen]);
    assert(length == want);
    assert(memcmp(data, exp->expected[exp->seen], length) == 0);
    exp->seen++;
}

static void test_fragmentation_and_growth(void)
{
    char big[6000];
    memset(big, 'a', sizeof(big) - 1);
    big[0] = '{';
    big[sizeof(big) - 2] = '}';
    big[sizeof(big) - 1] = '\0';

    const char *l1 = "{\"id\":1}";
    const char *l2 = big;
    const char *l3 = "{\"id\":3}";
    const char *expected[] = {l1, l2, l3};

    size_t total = strlen(l1) + 2 + strlen(l2) + 1 + strlen(l3) + 1;
    char *wire = malloc(total + 1);
    assert(wire);
    snprintf(wire, total + 1, "%s\n\n%s\n%s\n", l1, l2, l3);

    size_t steps[] = {1, 2, 3, 7, 13, 64, 511, 4096, total};
    for (size_t s = 0; s < sizeof(steps) / sizeof(*steps); s++) {
        size_t frag = steps[s];
        PCLineBuffer buf = {0};
        buf.limit = 8192;
        LineExpectation exp = {expected, 3, 0};
        size_t off = 0;
        while (off < total) {
            size_t n = frag < total - off ? frag : total - off;
            size_t consumed = 0;
            assert(PCLineBufferFeed(&buf, wire + off, n, record_line, &exp, &consumed));
            assert(consumed == n);
            off += n;
        }
        assert(exp.seen == 3);
        assert(buf.length == 0);
        assert(buf.skipping == 0);
        PCLineBufferReset(&buf, 0);
    }
    free(wire);
}

static void test_oversized_line_discard(void)
{
    const char *prefix = "{\"partial\":";
    char oversized[200];
    memset(oversized, 'x', sizeof(oversized) - 1);
    oversized[sizeof(oversized) - 1] = '\0';
    const char *ok1 = "{\"ok\":1}";
    const char *ok2 = "{\"ok\":2}";
    const char *expected[] = {ok1, ok2};

    size_t total = strlen(prefix) + strlen(oversized) + 1 + strlen(ok1) + 1 + strlen(ok2) + 1;
    char *wire = malloc(total + 1);
    assert(wire);
    snprintf(wire, total + 1, "%s%s\n%s\n%s\n", prefix, oversized, ok1, ok2);

    size_t frags[] = {1, 5, 16, 31, 64, total};
    for (size_t f = 0; f < sizeof(frags) / sizeof(*frags); f++) {
        size_t frag = frags[f];
        PCLineBuffer buf = {0};
        buf.limit = 64;
        LineExpectation exp = {expected, 2, 0};
        size_t off = 0;
        while (off < total) {
            size_t n = frag < total - off ? frag : total - off;
            size_t consumed = 0;
            assert(PCLineBufferFeed(&buf, wire + off, n, record_line, &exp, &consumed));
            assert(consumed == n);
            off += n;
        }
        assert(exp.seen == 2);
        assert(buf.length == 0);
        assert(buf.skipping == 0);
        PCLineBufferReset(&buf, 0);
    }

    // Also test a valid line followed immediately by an oversized line, then another valid line.
    const char *seq = "{\"a\":1}\n"
                      "0123456789012345678901234567890123456789012345678901234567890123456789\n"
                      "{\"b\":2}\n";
    const char *expected2[] = {"{\"a\":1}", "{\"b\":2}"};
    PCLineBuffer buf = {0};
    buf.limit = 32;
    LineExpectation exp2 = {expected2, 2, 0};
    size_t consumed = 0;
    assert(PCLineBufferFeed(&buf, seq, strlen(seq), record_line, &exp2, &consumed));
    assert(consumed == strlen(seq));
    assert(exp2.seen == 2);
    assert(buf.length == 0 && buf.skipping == 0);
    PCLineBufferReset(&buf, 0);
    free(wire);
}

static void test_midway_and_skip_partial(void)
{
    char tmpl[] = "/tmp/pc_line_buf_test_XXXXXX";
    int fd = mkstemp(tmpl);
    assert(fd >= 0);
    unlink(tmpl);

    const char *content = "first-line\nsecond-line\nthird\n";
    size_t len = strlen(content);
    assert(write(fd, content, len) == (ssize_t)len);

    assert(PCLineStartsMidway(fd, 0) == 0);
    assert(PCLineStartsMidway(fd, 1) == 1);
    assert(PCLineStartsMidway(fd, 10) == 1);
    assert(PCLineStartsMidway(fd, 11) == 0);
    assert(PCLineStartsMidway(fd, 12) == 1);
    assert(PCLineStartsMidway(fd, 23) == 0);
    assert(PCLineStartsMidway(fd, (off_t)(len + 100)) == 1);

    // Start midway at offset 5 ("-line\nsecond-line\nthird\n"): "first-line" tail must be skipped.
    const char *expected_mid[] = {"second-line", "third"};
    PCLineBuffer buf = {0};
    buf.limit = 1024;
    PCLineBufferReset(&buf, PCLineStartsMidway(fd, 5));
    assert(buf.skipping == 1);
    LineExpectation exp_mid = {expected_mid, 2, 0};
    assert(lseek(fd, 5, SEEK_SET) == 5);
    char chunk[4];
    ssize_t r;
    while ((r = read(fd, chunk, sizeof(chunk))) > 0) {
        size_t consumed = 0;
        assert(PCLineBufferFeed(&buf, chunk, (size_t)r, record_line, &exp_mid, &consumed));
        assert(consumed == (size_t)r);
    }
    assert(r == 0);
    assert(exp_mid.seen == 2);
    assert(buf.skipping == 0 && buf.length == 0);

    // Start cleanly at line boundary offset 11 ("second-line\nthird\n").
    PCLineBufferReset(&buf, PCLineStartsMidway(fd, 11));
    assert(buf.skipping == 0);
    LineExpectation exp_clean = {expected_mid, 2, 0};
    assert(lseek(fd, 11, SEEK_SET) == 11);
    while ((r = read(fd, chunk, sizeof(chunk))) > 0) {
        size_t consumed = 0;
        assert(PCLineBufferFeed(&buf, chunk, (size_t)r, record_line, &exp_clean, &consumed));
        assert(consumed == (size_t)r);
    }
    assert(r == 0);
    assert(exp_clean.seen == 2);

    PCLineBufferReset(&buf, 0);
    close(fd);
}

int main(void)
{
    test_fragmentation_and_growth();
    test_oversized_line_discard();
    test_midway_and_skip_partial();
    puts("PASS: bounded line buffer fragmentation, oversized line skipping, and midway start checks");
    return 0;
}
