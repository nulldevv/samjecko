#import "OGQRGenerator.h"
#include <string.h>
#include <stdint.h>

// Compact Byte-mode QR Code encoder (Versions 1..5, EC Level L, single block, up to 106 UTF-8 bytes)
typedef struct {
    int version;
    int size;
    int totalCodewords;
    int dataCodewords;
    int ecCodewords;
    int alignPos; // 0 for V1, else single second coordinate (6, alignPos)
} OGQRVersionInfo;

static const OGQRVersionInfo kOGQRVersions[] = {
    { 1, 21,  26,  19,  7,  0 },
    { 2, 25,  44,  34, 10, 18 },
    { 3, 29,  70,  55, 15, 22 },
    { 4, 33, 100,  80, 20, 26 },
    { 5, 37, 134, 108, 26, 30 },
};

static uint8_t gfMul(uint8_t x, uint8_t y)
{
    uint8_t r = 0;
    for (int i = 0; i < 8; i++) {
        if (y & 1) r ^= x;
        BOOL hi = (x & 0x80) != 0;
        x <<= 1;
        if (hi) x ^= 0x1D; // 0x11D mod 256
        y >>= 1;
    }
    return r;
}

static void rsComputeEC(const uint8_t *data, int dataLen, int ecLen, uint8_t *outEC)
{
    uint8_t gen[32];
    memset(gen, 0, sizeof(gen));
    gen[ecLen - 1] = 1;
    uint8_t root = 1;
    for (int i = 0; i < ecLen; i++) {
        for (int j = 0; j < ecLen; j++) {
            gen[j] = gfMul(gen[j], root);
            if (j + 1 < ecLen) gen[j] ^= gen[j + 1];
        }
        root = gfMul(root, 2);
    }
    memset(outEC, 0, (size_t)ecLen);
    for (int i = 0; i < dataLen; i++) {
        uint8_t factor = data[i] ^ outEC[0];
        memmove(outEC, outEC + 1, (size_t)(ecLen - 1));
        outEC[ecLen - 1] = 0;
        for (int j = 0; j < ecLen; j++) {
            outEC[j] ^= gfMul(gen[j], factor);
        }
    }
}

static void qrSetModule(uint8_t *grid, uint8_t *isFunc, int size, int r, int c, int dark)
{
    if (r < 0 || r >= size || c < 0 || c >= size) return;
    grid[r * size + c] = dark ? 1 : 0;
    isFunc[r * size + c] = 1;
}

static void qrDrawFinder(uint8_t *grid, uint8_t *isFunc, int size, int top, int left)
{
    for (int dr = -1; dr <= 7; dr++) {
        for (int dc = -1; dc <= 7; dc++) {
            int r = top + dr, c = left + dc;
            if (r < 0 || r >= size || c < 0 || c >= size) continue;
            BOOL dark = (dr >= 0 && dr <= 6 && dc >= 0 && dc <= 6) &&
                        (dr == 0 || dr == 6 || dc == 0 || dc == 6 || (dr >= 2 && dr <= 4 && dc >= 2 && dc <= 4));
            qrSetModule(grid, isFunc, size, r, c, dark ? 1 : 0);
        }
    }
}

static void qrDrawAlign(uint8_t *grid, uint8_t *isFunc, int size, int cr, int cc)
{
    for (int dr = -2; dr <= 2; dr++) {
        for (int dc = -2; dc <= 2; dc++) {
            BOOL dark = (dr == -2 || dr == 2 || dc == -2 || dc == 2 || (dr == 0 && dc == 0));
            qrSetModule(grid, isFunc, size, cr + dr, cc + dc, dark ? 1 : 0);
        }
    }
}

static void qrDrawFormatBits(uint8_t *grid, uint8_t *isFunc, int size, int mask)
{
    // Format info: EC-L = 01, mask = 0..7 -> 5-bit data, BCH(15,5) masked by 0x5412
    int data = (1 << 3) | (mask & 7);
    int rem = data;
    for (int i = 0; i < 10; i++) rem = (rem << 1) ^ (((rem >> 9) & 1) * 0x537);
    int bits = ((data << 10) | rem) ^ 0x5412;

    for (int i = 0; i <= 5; i++) qrSetModule(grid, isFunc, size, 8, i, (bits >> i) & 1);
    qrSetModule(grid, isFunc, size, 8, 7, (bits >> 6) & 1);
    qrSetModule(grid, isFunc, size, 8, 8, (bits >> 7) & 1);
    qrSetModule(grid, isFunc, size, 7, 8, (bits >> 8) & 1);
    for (int i = 9; i < 15; i++) qrSetModule(grid, isFunc, size, 14 - i, 8, (bits >> i) & 1);

    for (int i = 0; i < 8; i++) qrSetModule(grid, isFunc, size, size - 1 - i, 8, (bits >> i) & 1);
    for (int i = 8; i < 15; i++) qrSetModule(grid, isFunc, size, 8, size - 15 + i, (bits >> i) & 1);
    qrSetModule(grid, isFunc, size, size - 8, 8, 1); // dark module
}

static int qrPenalty(const uint8_t *grid, int size)
{
    int pen = 0;
    for (int r = 0; r < size; r++) {
        int runColor = grid[r * size], runLen = 1;
        for (int c = 1; c < size; c++) {
            int col = grid[r * size + c];
            if (col == runColor) {
                runLen++;
                if (runLen == 5) pen += 3;
                else if (runLen > 5) pen += 1;
            } else {
                runColor = col;
                runLen = 1;
            }
        }
    }
    for (int c = 0; c < size; c++) {
        int runColor = grid[c], runLen = 1;
        for (int r = 1; r < size; r++) {
            int col = grid[r * size + c];
            if (col == runColor) {
                runLen++;
                if (runLen == 5) pen += 3;
                else if (runLen > 5) pen += 1;
            } else {
                runColor = col;
                runLen = 1;
            }
        }
    }
    for (int r = 0; r < size - 1; r++) {
        for (int c = 0; c < size - 1; c++) {
            int v = grid[r * size + c];
            if (v == grid[r * size + c + 1] && v == grid[(r + 1) * size + c] && v == grid[(r + 1) * size + c + 1]) {
                pen += 3;
            }
        }
    }
    return pen;
}

@implementation OGQRGenerator

+ (UIImage *)qrImageForString:(NSString *)string size:(CGFloat)pixelSize
{
    NSData *utf8 = [string dataUsingEncoding:NSUTF8StringEncoding];
    if (!utf8.length || utf8.length > 106) return nil;

    const OGQRVersionInfo *v = NULL;
    for (size_t i = 0; i < sizeof(kOGQRVersions) / sizeof(kOGQRVersions[0]); i++) {
        if ((int)utf8.length <= kOGQRVersions[i].dataCodewords - 2) {
            v = &kOGQRVersions[i];
            break;
        }
    }
    if (!v) return nil;

    uint8_t allCodewords[134];
    memset(allCodewords, 0, sizeof(allCodewords));

    // Build bit stream: Mode 0100 (Byte), 8-bit count, UTF-8 bytes, 0000 terminator, pad bytes 0xEC/0x11
    uint8_t bits[108 * 8];
    int bitLen = 0;
    #define PUSH_BITS(val, count) do { \
        for (int _b = (count) - 1; _b >= 0; _b--) bits[bitLen++] = (uint8_t)(((val) >> _b) & 1); \
    } while (0)

    PUSH_BITS(0x4, 4);
    PUSH_BITS((int)utf8.length, 8);
    const uint8_t *bytes = (const uint8_t *)utf8.bytes;
    for (NSUInteger i = 0; i < utf8.length; i++) PUSH_BITS(bytes[i], 8);

    int capBits = v->dataCodewords * 8;
    int term = capBits - bitLen;
    if (term > 4) term = 4;
    if (term > 0) PUSH_BITS(0, term);
    while (bitLen % 8 != 0) bits[bitLen++] = 0;

    int byteIdx = 0;
    for (int i = 0; i < bitLen; i += 8) {
        uint8_t b = 0;
        for (int j = 0; j < 8; j++) b = (uint8_t)((b << 1) | bits[i + j]);
        allCodewords[byteIdx++] = b;
    }
    static const uint8_t pad[2] = { 0xEC, 0x11 };
    for (int p = 0; byteIdx < v->dataCodewords; p++) {
        allCodewords[byteIdx++] = pad[p & 1];
    }
    rsComputeEC(allCodewords, v->dataCodewords, v->ecCodewords, allCodewords + v->dataCodewords);
    #undef PUSH_BITS

    int sz = v->size;
    uint8_t baseGrid[37 * 37];
    uint8_t isFunc[37 * 37];
    memset(baseGrid, 0, sizeof(baseGrid));
    memset(isFunc, 0, sizeof(isFunc));

    qrDrawFinder(baseGrid, isFunc, sz, 0, 0);
    qrDrawFinder(baseGrid, isFunc, sz, 0, sz - 7);
    qrDrawFinder(baseGrid, isFunc, sz, sz - 7, 0);

    for (int i = 8; i < sz - 8; i++) {
        qrSetModule(baseGrid, isFunc, sz, 6, i, (i & 1) == 0);
        qrSetModule(baseGrid, isFunc, sz, i, 6, (i & 1) == 0);
    }
    if (v->alignPos > 0) qrDrawAlign(baseGrid, isFunc, sz, v->alignPos, v->alignPos);

    // Reserve format areas
    qrDrawFormatBits(baseGrid, isFunc, sz, 0);

    // Place data bits in zig-zag order
    int bitIdx = 0;
    int totalBits = v->totalCodewords * 8;
    int dir = -1;
    int col = sz - 1;
    while (col > 0) {
        if (col == 6) col--;
        for (int i = 0; i < sz; i++) {
            int r = (dir < 0) ? (sz - 1 - i) : i;
            for (int dx = 0; dx < 2; dx++) {
                int c = col - dx;
                if (!isFunc[r * sz + c]) {
                    int dark = 0;
                    if (bitIdx < totalBits) {
                        dark = (allCodewords[bitIdx >> 3] >> (7 - (bitIdx & 7))) & 1;
                        bitIdx++;
                    }
                    baseGrid[r * sz + c] = (uint8_t)dark;
                }
            }
        }
        dir = -dir;
        col -= 2;
    }

    // Pick best mask 0..7
    uint8_t bestGrid[37 * 37];
    int bestPen = 1000000000;
    for (int mask = 0; mask < 8; mask++) {
        uint8_t trial[37 * 37];
        uint8_t fcopy[37 * 37];
        memcpy(trial, baseGrid, (size_t)(sz * sz));
        memcpy(fcopy, isFunc, (size_t)(sz * sz));
        for (int r = 0; r < sz; r++) {
            for (int c = 0; c < sz; c++) {
                if (fcopy[r * sz + c]) continue;
                BOOL inv = NO;
                switch (mask) {
                    case 0: inv = ((r + c) % 2) == 0; break;
                    case 1: inv = (r % 2) == 0; break;
                    case 2: inv = (c % 3) == 0; break;
                    case 3: inv = ((r + c) % 3) == 0; break;
                    case 4: inv = (((r / 2) + (c / 3)) % 2) == 0; break;
                    case 5: inv = ((r * c) % 2 + (r * c) % 3) == 0; break;
                    case 6: inv = ((((r * c) % 2) + ((r * c) % 3)) % 2) == 0; break;
                    case 7: inv = ((((r + c) % 2) + ((r * c) % 3)) % 2) == 0; break;
                }
                if (inv) trial[r * sz + c] ^= 1;
            }
        }
        qrDrawFormatBits(trial, fcopy, sz, mask);
        int pen = qrPenalty(trial, sz);
        if (pen < bestPen) {
            bestPen = pen;
            memcpy(bestGrid, trial, (size_t)(sz * sz));
        }
    }

    int quiet = 4;
    int modules = sz + quiet * 2;
    CGFloat scale = [[UIScreen mainScreen] scale];
    if (scale < 1.0) scale = 1.0;
    int modPx = (int)floor((pixelSize * scale) / modules);
    if (modPx < 2) modPx = 2;
    int imgPx = modPx * modules;

    UIGraphicsBeginImageContextWithOptions(CGSizeMake(imgPx, imgPx), YES, 1.0);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    CGContextSetRGBFillColor(ctx, 1.0, 1.0, 1.0, 1.0);
    CGContextFillRect(ctx, CGRectMake(0, 0, imgPx, imgPx));
    CGContextSetRGBFillColor(ctx, 0.05, 0.05, 0.07, 1.0);
    for (int r = 0; r < sz; r++) {
        for (int c = 0; c < sz; c++) {
            if (bestGrid[r * sz + c]) {
                CGContextFillRect(ctx, CGRectMake((c + quiet) * modPx, (r + quiet) * modPx, modPx, modPx));
            }
        }
    }
    UIImage *raw = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return [UIImage imageWithCGImage:raw.CGImage scale:scale orientation:UIImageOrientationUp];
}

@end
