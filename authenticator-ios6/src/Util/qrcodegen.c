#include <assert.h>
#include <limits.h>
#include <stdlib.h>
#include <string.h>
#include "qrcodegen.h"

#if defined(__GNUC__) || defined(__clang__)
#pragma GCC diagnostic ignored "-Wsign-compare"
#pragma GCC diagnostic ignored "-Wunused-parameter"
#endif

/* Forward declarations */
static void appendBitsToBuffer(unsigned int val, int numBits, uint8_t buffer[], int *bitLen);
static int getNumDataCodewords(int version, enum qrcodegen_Ecc ecl);
static int getNumRawDataModules(int ver);

static const int8_t ECC_CODEWORDS_PER_BLOCK[4][41] = {
    // Version: (0), 1,  2,  3,  4,  5,  6,  7,  8,  9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31, 32, 33, 34, 35, 36, 37, 38, 39, 40
    {-1,  7, 10, 15, 20, 26, 18, 20, 24, 30, 18, 20, 24, 26, 30, 22, 24, 28, 30, 28, 28, 28, 28, 30, 30, 26, 28, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30}, // Low
    {-1, 10, 16, 26, 18, 24, 16, 18, 22, 22, 26, 30, 22, 22, 24, 24, 28, 28, 26, 26, 26, 26, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28}, // Medium
    {-1, 13, 22, 18, 26, 18, 24, 18, 22, 20, 24, 28, 26, 24, 20, 30, 24, 28, 28, 26, 30, 28, 30, 30, 30, 30, 28, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30}, // Quartile
    {-1, 17, 28, 22, 16, 22, 28, 26, 26, 24, 28, 24, 28, 22, 24, 24, 30, 28, 28, 26, 28, 30, 24, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30}, // High
};

static const int8_t NUM_ERROR_CORRECTION_BLOCKS[4][41] = {
    // Version: (0), 1,  2,  3,  4,  5,  6,  7,  8,  9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31, 32, 33, 34, 35, 36, 37, 38, 39, 40
    {-1,  1,  1,  1,  1,  1,  2,  2,  2,  2,  4,  4,  4,  4,  4,  6,  6,  6,  6,  7,  8,  8,  9,  9, 10, 12, 12, 12, 13, 14, 15, 16, 17, 18, 19, 19, 20, 21, 22, 24, 25}, // Low
    {-1,  1,  1,  1,  2,  2,  4,  4,  4,  5,  5,  5,  8,  9,  9, 10, 10, 11, 13, 14, 16, 17, 17, 18, 20, 21, 23, 25, 26, 28, 29, 31, 33, 35, 37, 38, 40, 43, 45, 47, 49}, // Medium
    {-1,  1,  1,  2,  2,  4,  4,  6,  6,  8,  8,  8, 10, 12, 16, 12, 17, 16, 18, 21, 20, 23, 23, 25, 27, 29, 34, 34, 35, 38, 40, 43, 45, 48, 51, 53, 56, 59, 62, 65, 68}, // Quartile
    {-1,  1,  1,  2,  4,  4,  4,  5,  6,  8,  8, 11, 11, 16, 16, 18, 16, 19, 21, 25, 25, 25, 34, 30, 32, 35, 37, 40, 42, 45, 48, 51, 54, 57, 60, 63, 66, 70, 72, 74, 79}, // High
};

int qrcodegen_getSize(const uint8_t qrcode[]) {
    assert(qrcode != NULL);
    int result = qrcode[0];
    assert(result >= 21 && result <= 177 && (result & 3) == 1);
    return result;
}

bool qrcodegen_getModule(const uint8_t qrcode[], int x, int y) {
    int qrsize = qrcodegen_getSize(qrcode);
    if (x < 0 || x >= qrsize || y < 0 || y >= qrsize) {
        return false;
    }
    int index = y * qrsize + x;
    int bitIndex = index & 7;
    int byteIndex = (index >> 3) + 1;
    return ((qrcode[byteIndex] >> bitIndex) & 1) != 0;
}

static void setModule(uint8_t qrcode[], int x, int y, bool isDark) {
    int qrsize = qrcode[0];
    int index = y * qrsize + x;
    int bitIndex = index & 7;
    int byteIndex = (index >> 3) + 1;
    if (isDark) {
        qrcode[byteIndex] |= (uint8_t)(1 << bitIndex);
    } else {
        qrcode[byteIndex] &= (uint8_t)~(1 << bitIndex);
    }
}

static void setModuleBounded(uint8_t qrcode[], int x, int y, bool isDark) {
    int qrsize = qrcode[0];
    if (x >= 0 && x < qrsize && y >= 0 && y < qrsize) {
        setModule(qrcode, x, y, isDark);
    }
}

static bool getModuleBounded(const uint8_t qrcode[], int x, int y) {
    int qrsize = qrcode[0];
    if (x >= 0 && x < qrsize && y >= 0 && y < qrsize) {
        return qrcodegen_getModule(qrcode, x, y);
    }
    return false;
}

static bool hasFlag(const uint8_t qrflag[], int x, int y) {
    int qrsize = qrflag[0];
    int index = y * qrsize + x;
    return ((qrflag[(index >> 3) + 1] >> (index & 7)) & 1) != 0;
}

static void setFlag(uint8_t qrflag[], int x, int y) {
    int qrsize = qrflag[0];
    int index = y * qrsize + x;
    qrflag[(index >> 3) + 1] |= (uint8_t)(1 << (index & 7));
}

static void drawFinderPattern(uint8_t qrcode[], uint8_t qrflag[], int ox, int oy) {
    for (int dy = -4; dy <= 4; dy++) {
        for (int dx = -4; dx <= 4; dx++) {
            int dist = abs(dx) > abs(dy) ? abs(dx) : abs(dy);
            int xx = ox + dx;
            int yy = oy + dy;
            if (xx >= 0 && xx < qrcode[0] && yy >= 0 && yy < qrcode[0]) {
                setModule(qrcode, xx, yy, dist != 2 && dist != 4);
                setFlag(qrflag, xx, yy);
            }
        }
    }
}

static void drawAlignmentPattern(uint8_t qrcode[], uint8_t qrflag[], int ox, int oy) {
    for (int dy = -2; dy <= 2; dy++) {
        for (int dx = -2; dx <= 2; dx++) {
            int dist = abs(dx) > abs(dy) ? abs(dx) : abs(dy);
            setModule(qrcode, ox + dx, oy + dy, dist != 1);
            setFlag(qrflag, ox + dx, oy + dy);
        }
    }
}

static int getAlignmentPatternPositions(int version, uint8_t result[7]) {
    if (version == 1) return 0;
    int num = version / 7 + 2;
    int step = (version == 32) ? 26 : (version * 4 + num * 2 + 1) / (num * 2 - 2) * 2;
    for (int i = num - 1, pos = version * 4 + 10; i >= 1; i--, pos -= step) {
        result[i] = (uint8_t)pos;
    }
    result[0] = 6;
    return num;
}

static void initializeFunctionModules(int version, enum qrcodegen_Ecc ecl, uint8_t qrcode[], uint8_t qrflag[]) {
    int qrsize = version * 4 + 17;
    qrcode[0] = (uint8_t)qrsize;
    qrflag[0] = (uint8_t)qrsize;
    memset(qrcode + 1, 0, (qrsize * qrsize + 7) / 8);
    memset(qrflag + 1, 0, (qrsize * qrsize + 7) / 8);

    drawFinderPattern(qrcode, qrflag, 3, 3);
    drawFinderPattern(qrcode, qrflag, qrsize - 4, 3);
    drawFinderPattern(qrcode, qrflag, 3, qrsize - 4);

    uint8_t alignPatPos[7];
    int numAlign = getAlignmentPatternPositions(version, alignPatPos);
    for (int i = 0; i < numAlign; i++) {
        for (int j = 0; j < numAlign; j++) {
            if ((i == 0 && j == 0) || (i == 0 && j == numAlign - 1) || (i == numAlign - 1 && j == 0)) continue;
            drawAlignmentPattern(qrcode, qrflag, alignPatPos[i], alignPatPos[j]);
        }
    }

    for (int i = 0; i < qrsize; i++) {
        setModuleBounded(qrcode, 6, i, (i % 2 == 0));
        setFlag(qrflag, 6, i);
        setModuleBounded(qrcode, i, 6, (i % 2 == 0));
        setFlag(qrflag, i, 6);
    }

    setModule(qrcode, 8, qrsize - 8, true);
    setFlag(qrflag, 8, qrsize - 8);

    for (int i = 0; i < 9; i++) {
        setFlag(qrflag, 8, i);
        setFlag(qrflag, i, 8);
        setFlag(qrflag, qrsize - 1 - i, 8);
        setFlag(qrflag, 8, qrsize - 1 - i);
    }
}

static void drawFormatBits(enum qrcodegen_Ecc ecl, enum qrcodegen_Mask mask, uint8_t qrcode[]) {
    int qrsize = qrcode[0];
    int data;
    switch (ecl) {
        case qrcodegen_Ecc_LOW:      data = 1; break;
        case qrcodegen_Ecc_MEDIUM:   data = 0; break;
        case qrcodegen_Ecc_QUARTILE: data = 3; break;
        case qrcodegen_Ecc_HIGH:     data = 2; break;
        default: return;
    }
    data = (data << 3) | (int)mask;
    int rem = data;
    for (int i = 0; i < 10; i++) rem = (rem << 1) ^ ((rem >> 9) * 0x537);
    int bits = ((data << 10) | rem) ^ 0x5412;

    for (int i = 0; i <= 5; i++) setModule(qrcode, 8, i, ((bits >> i) & 1) != 0);
    setModule(qrcode, 8, 7, ((bits >> 6) & 1) != 0);
    setModule(qrcode, 8, 8, ((bits >> 7) & 1) != 0);
    setModule(qrcode, 7, 8, ((bits >> 8) & 1) != 0);
    for (int i = 9; i < 15; i++) setModule(qrcode, 14 - i, 8, ((bits >> i) & 1) != 0);

    for (int i = 0; i < 8; i++) setModule(qrcode, qrsize - 1 - i, 8, ((bits >> i) & 1) != 0);
    for (int i = 8; i < 15; i++) setModule(qrcode, 8, qrsize - 15 + i, ((bits >> i) & 1) != 0);
}

static uint8_t reedSolomonMultiply(uint8_t x, uint8_t y) {
    int z = 0;
    for (int i = 7; i >= 0; i--) {
        z = (z << 1) ^ ((z >> 8) * 0x11D);
        z ^= ((y >> i) & 1) * x;
    }
    return (uint8_t)z;
}

static void reedSolomonComputeDivisor(int degree, uint8_t result[]) {
    memset(result, 0, (size_t)degree * sizeof(result[0]));
    result[degree - 1] = 1;
    uint8_t root = 1;
    for (int i = 0; i < degree; i++) {
        for (int j = 0; j < degree; j++) {
            result[j] = reedSolomonMultiply(result[j], root);
            if (j + 1 < degree) result[j] ^= result[j + 1];
        }
        root = reedSolomonMultiply(root, 0x02);
    }
}

static void reedSolomonComputeRemainder(const uint8_t data[], int dataLen,
                                       const uint8_t divisor[], int degree, uint8_t result[]) {
    memset(result, 0, (size_t)degree * sizeof(result[0]));
    for (int i = 0; i < dataLen; i++) {
        uint8_t factor = data[i] ^ result[0];
        memmove(&result[0], &result[1], (size_t)(degree - 1) * sizeof(result[0]));
        result[degree - 1] = 0;
        for (int j = 0; j < degree; j++) {
            result[j] ^= reedSolomonMultiply(divisor[j], factor);
        }
    }
}

static int getNumDataCodewords(int version, enum qrcodegen_Ecc ecl) {
    int v = version, e = (int)ecl;
    return getNumRawDataModules(v) / 8 - ECC_CODEWORDS_PER_BLOCK[e][v] * NUM_ERROR_CORRECTION_BLOCKS[e][v];
}

static int getNumRawDataModules(int ver) {
    int result = (16 * ver + 128) * ver + 64;
    if (ver >= 2) {
        int numAlign = ver / 7 + 2;
        result -= (25 * numAlign - 10) * numAlign - 55;
        if (ver >= 7) result -= 36;
    }
    return result;
}

static void appendBitsToBuffer(unsigned int val, int numBits, uint8_t buffer[], int *bitLen) {
    assert(bitLen != NULL);
    for (int i = numBits - 1; i >= 0; i--) {
        buffer[*bitLen >> 3] |= (uint8_t)(((val >> i) & 1) << (7 - (*bitLen & 7)));
        (*bitLen)++;
    }
}

static void addEccAndInterleave(uint8_t data[], int version, enum qrcodegen_Ecc ecl, uint8_t result[]) {
    int numBlocks = NUM_ERROR_CORRECTION_BLOCKS[(int)ecl][version];
    int blockEccLen = ECC_CODEWORDS_PER_BLOCK[(int)ecl][version];
    int rawCodewords = getNumRawDataModules(version) / 8;
    int numShortBlocks = numBlocks - rawCodewords % numBlocks;
    int shortBlockLen = rawCodewords / numBlocks;

    uint8_t rsDivisor[30];
    reedSolomonComputeDivisor(blockEccLen, rsDivisor);

    const uint8_t *dat = data;
    uint8_t ecc[30];
    for (int i = 0; i < numBlocks; i++) {
        int datLen = shortBlockLen - blockEccLen + (i >= numShortBlocks ? 1 : 0);
        reedSolomonComputeRemainder(dat, datLen, rsDivisor, blockEccLen, ecc);
        int k = i;
        for (int j = 0; j < datLen; j++, k += numBlocks) {
            if (j == shortBlockLen - blockEccLen) k -= numShortBlocks;
            result[k] = dat[j];
        }
        k = data[0] * 0 + (rawCodewords - blockEccLen * numBlocks) + i;
        for (int j = 0; j < blockEccLen; j++, k += numBlocks) {
            result[k] = ecc[j];
        }
        dat += datLen;
    }
}

static bool getMask(enum qrcodegen_Mask mask, int x, int y) {
    switch (mask) {
        case qrcodegen_Mask_0: return (x + y) % 2 == 0;
        case qrcodegen_Mask_1: return y % 2 == 0;
        case qrcodegen_Mask_2: return x % 3 == 0;
        case qrcodegen_Mask_3: return (x + y) % 3 == 0;
        case qrcodegen_Mask_4: return (x / 3 + y / 2) % 2 == 0;
        case qrcodegen_Mask_5: return (x * y) % 2 + (x * y) % 3 == 0;
        case qrcodegen_Mask_6: return ((x * y) % 2 + (x * y) % 3) % 2 == 0;
        case qrcodegen_Mask_7: return ((x + y) % 2 + (x * y) % 3) % 2 == 0;
        default: return false;
    }
}

static void drawCodewords(const uint8_t data[], int version, enum qrcodegen_Ecc ecl,
                          enum qrcodegen_Mask mask, uint8_t qrcode[], const uint8_t qrflag[]) {
    int qrsize = qrcode[0];
    int bitIndex = 0;
    int rawModules = getNumRawDataModules(version);

    for (int right = qrsize - 1; right >= 1; right -= 2) {
        if (right == 6) right = 5;
        for (int vert = 0; vert < qrsize; vert++) {
            for (int j = 0; j < 2; j++) {
                int x = right - j;
                bool upward = ((right + 1) & 2) == 0;
                int y = upward ? qrsize - 1 - vert : vert;
                if (!hasFlag(qrflag, x, y) && bitIndex < rawModules) {
                    bool dark = ((data[bitIndex >> 3] >> (7 - (bitIndex & 7))) & 1) != 0;
                    if (getMask(mask, x, y)) dark = !dark;
                    setModule(qrcode, x, y, dark);
                    bitIndex++;
                }
            }
        }
    }
}

static long getPenaltyScore(const uint8_t qrcode[]) {
    int qrsize = qrcode[0];
    long result = 0;
    // Row runs
    for (int y = 0; y < qrsize; y++) {
        bool color = false;
        int run = 0;
        for (int x = 0; x < qrsize; x++) {
            bool c = qrcodegen_getModule(qrcode, x, y);
            if (c == color) {
                run++;
                if (run == 5) result += 3;
                else if (run > 5) result++;
            } else {
                color = c;
                run = 1;
            }
        }
    }
    // Col runs
    for (int x = 0; x < qrsize; x++) {
        bool color = false;
        int run = 0;
        for (int y = 0; y < qrsize; y++) {
            bool c = qrcodegen_getModule(qrcode, x, y);
            if (c == color) {
                run++;
                if (run == 5) result += 3;
                else if (run > 5) result++;
            } else {
                color = c;
                run = 1;
            }
        }
    }
    // 2x2 blocks
    for (int y = 0; y < qrsize - 1; y++) {
        for (int x = 0; x < qrsize - 1; x++) {
            bool c = qrcodegen_getModule(qrcode, x, y);
            if (c == qrcodegen_getModule(qrcode, x + 1, y) &&
                c == qrcodegen_getModule(qrcode, x, y + 1) &&
                c == qrcodegen_getModule(qrcode, x + 1, y + 1)) {
                result += 3;
            }
        }
    }
    return result;
}

bool qrcodegen_encodeBinary(uint8_t dataAndTemp[], size_t dataLen, uint8_t qrcode[],
    enum qrcodegen_Ecc ecl, int minVersion, int maxVersion, enum qrcodegen_Mask mask, bool boostEcl) {

    assert(minVersion >= 1 && minVersion <= 40);
    assert(maxVersion >= minVersion && maxVersion <= 40);

    // Find smallest version that fits
    int version;
    int dataCapacity;
    for (version = minVersion; ; version++) {
        dataCapacity = getNumDataCodewords(version, ecl);
        int headerBits = 4 + (version <= 9 ? 8 : 16);
        if ((int)dataLen * 8 + headerBits <= dataCapacity * 8) break;
        if (version >= maxVersion) return false;
    }

    int bitLen = 0;
    uint8_t dataBuffer[qrcodegen_BUFFER_LEN_MAX];
    memset(dataBuffer, 0, sizeof(dataBuffer));

    // Byte mode indicator: 0100
    appendBitsToBuffer(0x4, 4, dataBuffer, &bitLen);
    appendBitsToBuffer((unsigned int)dataLen, version <= 9 ? 8 : 16, dataBuffer, &bitLen);
    for (size_t i = 0; i < dataLen; i++) {
        appendBitsToBuffer(dataAndTemp[i], 8, dataBuffer, &bitLen);
    }

    // Terminator
    int capBits = dataCapacity * 8;
    int termBits = capBits - bitLen;
    if (termBits > 4) termBits = 4;
    appendBitsToBuffer(0, termBits, dataBuffer, &bitLen);
    // Pad to byte
    if (bitLen % 8 != 0) {
        appendBitsToBuffer(0, 8 - (bitLen % 8), dataBuffer, &bitLen);
    }
    // Pad bytes
    int padByte = 0xEC;
    while (bitLen < capBits) {
        appendBitsToBuffer(padByte, 8, dataBuffer, &bitLen);
        padByte ^= 0xEC ^ 0x11;
    }

    uint8_t interleaved[qrcodegen_BUFFER_LEN_MAX];
    addEccAndInterleave(dataBuffer, version, ecl, interleaved);

    uint8_t qrflag[qrcodegen_BUFFER_LEN_MAX];
    initializeFunctionModules(version, ecl, qrcode, qrflag);

    if (mask == qrcodegen_Mask_AUTO) {
        long minPenalty = LONG_MAX;
        enum qrcodegen_Mask bestMask = qrcodegen_Mask_0;
        for (int m = 0; m < 8; m++) {
            drawCodewords(interleaved, version, ecl, (enum qrcodegen_Mask)m, qrcode, qrflag);
            drawFormatBits(ecl, (enum qrcodegen_Mask)m, qrcode);
            long penalty = getPenaltyScore(qrcode);
            if (penalty < minPenalty) {
                minPenalty = penalty;
                bestMask = (enum qrcodegen_Mask)m;
            }
        }
        mask = bestMask;
    }

    drawCodewords(interleaved, version, ecl, mask, qrcode, qrflag);
    drawFormatBits(ecl, mask, qrcode);
    return true;
}

bool qrcodegen_encodeText(const char *text, uint8_t tempBuffer[], uint8_t qrcode[],
    enum qrcodegen_Ecc ecl, int minVersion, int maxVersion, enum qrcodegen_Mask mask, bool boostEcl) {
    if (text == NULL) return false;
    size_t len = strlen(text);
    memcpy(tempBuffer, text, len);
    return qrcodegen_encodeBinary(tempBuffer, len, qrcode, ecl, minVersion, maxVersion, mask, boostEcl);
}
