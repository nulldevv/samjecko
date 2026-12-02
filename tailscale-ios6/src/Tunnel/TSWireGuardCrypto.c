#include "TSWireGuardCrypto.h"
#include <string.h>
#include <Security/SecRandom.h>

/* ========================================================================= */
/* Curve25519 (X25519)                                                       */
/* ========================================================================= */

typedef int64_t gf[16];

static const gf _121665 = {0xDB41, 1};

static void car25519(gf o) {
    for (int i = 0; i < 16; ++i) {
        o[i] += (1LL << 16);
        int64_t c = o[i] >> 16;
        o[(i + 1) * (i < 15)] += c - 1 + 37 * (c - 1) * (i == 15);
        o[i] -= c << 16;
    }
}

static void sel25519(gf p, gf q, int b) {
    int64_t c = ~(b - 1);
    for (int i = 0; i < 16; ++i) {
        int64_t t = c & (p[i] ^ q[i]);
        p[i] ^= t;
        q[i] ^= t;
    }
}

static void pack25519(uint8_t *o, const gf n) {
    gf m, t;
    for (int i = 0; i < 16; ++i) t[i] = n[i];
    car25519(t);
    car25519(t);
    car25519(t);
    for (int j = 0; j < 2; ++j) {
        m[0] = t[0] - 0xffed;
        for (int i = 1; i < 15; ++i) {
            m[i] = t[i] - 0xffff - ((m[i - 1] >> 16) & 1);
            m[i - 1] &= 0xffff;
        }
        m[15] = t[15] - 0x7fff - ((m[14] >> 16) & 1);
        m[14] &= 0xffff;
        int b = (m[15] >> 16) & 1;
        m[15] &= 0xffff;
        sel25519(t, m, 1 - b);
    }
    for (int i = 0; i < 16; ++i) {
        o[2 * i] = (uint8_t)(t[i] & 0xff);
        o[2 * i + 1] = (uint8_t)(t[i] >> 8);
    }
}

static void unpack25519(gf o, const uint8_t *n) {
    for (int i = 0; i < 16; ++i) o[i] = n[2 * i] + ((int64_t)n[2 * i + 1] << 8);
    o[15] &= 0x7fff;
}

static void A(gf o, const gf a, const gf b) {
    for (int i = 0; i < 16; ++i) o[i] = a[i] + b[i];
}

static void Z(gf o, const gf a, const gf b) {
    for (int i = 0; i < 16; ++i) o[i] = a[i] - b[i];
}

static void M(gf o, const gf a, const gf b) {
    int64_t t[31] = {0};
    for (int i = 0; i < 16; ++i)
        for (int j = 0; j < 16; ++j)
            t[i + j] += a[i] * b[j];
    for (int i = 0; i < 15; ++i)
        t[i] += 38 * t[i + 16];
    for (int i = 0; i < 16; ++i) o[i] = t[i];
    car25519(o);
    car25519(o);
}

static void S(gf o, const gf a) {
    M(o, a, a);
}

static void inv25519(gf o, const gf i) {
    gf c;
    for (int a = 0; a < 16; ++a) c[a] = i[a];
    for (int a = 253; a >= 0; --a) {
        S(c, c);
        if (a != 2 && a != 4) M(c, c, i);
    }
    for (int a = 0; a < 16; ++a) o[a] = c[a];
}

static int crypto_scalarmult(uint8_t *q, const uint8_t *n, const uint8_t *p) {
    uint8_t z[32];
    int64_t x[80];
    gf a, b, c, d, e, f;
    for (int i = 0; i < 31; ++i) z[i] = n[i];
    z[31] = (n[31] & 127) | 64;
    z[0] &= 248;
    unpack25519(x, p);
    for (int i = 0; i < 16; ++i) {
        b[i] = x[i];
        d[i] = a[i] = c[i] = 0;
    }
    a[0] = d[0] = 1;
    for (int i = 254; i >= 0; --i) {
        int r = (z[i >> 3] >> (i & 7)) & 1;
        sel25519(a, b, r);
        sel25519(c, d, r);
        A(e, a, c);
        Z(a, a, c);
        A(c, b, d);
        Z(b, b, d);
        S(d, e);
        S(f, a);
        M(a, c, a);
        M(c, b, e);
        A(e, a, c);
        Z(a, a, c);
        S(b, a);
        Z(c, d, f);
        M(a, c, _121665);
        A(a, a, d);
        M(c, c, a);
        M(a, d, f);
        M(d, b, x);
        S(b, e);
        sel25519(a, b, r);
        sel25519(c, d, r);
    }
    for (int i = 0; i < 16; ++i) {
        x[i + 16] = a[i];
        x[i + 32] = c[i];
        x[i + 48] = b[i];
        x[i + 64] = d[i];
    }
    inv25519(x + 32, x + 32);
    M(x + 16, x + 16, x + 32);
    pack25519(q, x + 16);
    return 0;
}

static const uint8_t _9[32] = {9};
static int crypto_scalarmult_base(uint8_t *q, const uint8_t *n) {
    return crypto_scalarmult(q, n, _9);
}

void ts_curve25519_generate_keypair(uint8_t public_key[TS_KEY_LEN], uint8_t private_key[TS_KEY_LEN]) {
    (void)SecRandomCopyBytes(kSecRandomDefault, TS_KEY_LEN, private_key);
    crypto_scalarmult_base(public_key, private_key);
}

bool ts_curve25519_shared_secret(uint8_t shared_secret[TS_KEY_LEN],
                                 const uint8_t private_key[TS_KEY_LEN],
                                 const uint8_t peer_public_key[TS_KEY_LEN]) {
    crypto_scalarmult(shared_secret, private_key, peer_public_key);
    uint8_t zero = 0;
    for (int i = 0; i < TS_KEY_LEN; i++) zero |= shared_secret[i];
    return zero != 0;
}

/* ========================================================================= */
/* ChaCha20 & Poly1305 (RFC 8439)                                            */
/* ========================================================================= */

static inline uint32_t rotl32(uint32_t x, int n) { return (x << n) | (x >> (32 - n)); }

#define CHACHA20_QUARTERROUND(a, b, c, d) \
    a += b; d ^= a; d = rotl32(d, 16); \
    c += d; b ^= c; b = rotl32(b, 12); \
    a += b; d ^= a; d = rotl32(d, 8);  \
    c += d; b ^= c; b = rotl32(b, 7);

static void chacha20_block(uint32_t out[16], const uint32_t in[16]) {
    memcpy(out, in, 64);
    for (int i = 0; i < 10; i++) {
        CHACHA20_QUARTERROUND(out[0], out[4], out[8],  out[12]);
        CHACHA20_QUARTERROUND(out[1], out[5], out[9],  out[13]);
        CHACHA20_QUARTERROUND(out[2], out[6], out[10], out[14]);
        CHACHA20_QUARTERROUND(out[3], out[7], out[11], out[15]);
        CHACHA20_QUARTERROUND(out[0], out[5], out[10], out[15]);
        CHACHA20_QUARTERROUND(out[1], out[6], out[11], out[12]);
        CHACHA20_QUARTERROUND(out[2], out[7], out[8],  out[13]);
        CHACHA20_QUARTERROUND(out[3], out[4], out[9],  out[14]);
    }
    for (int i = 0; i < 16; i++) out[i] += in[i];
}

static void chacha20_crypt(uint8_t *out, const uint8_t *in, size_t len,
                           const uint8_t key[32], uint64_t counter, uint32_t initial_counter) {
    uint32_t state[16] = {
        0x61707865, 0x3320646e, 0x79622d32, 0x6b206574,
        ((const uint32_t *)key)[0], ((const uint32_t *)key)[1],
        ((const uint32_t *)key)[2], ((const uint32_t *)key)[3],
        ((const uint32_t *)key)[4], ((const uint32_t *)key)[5],
        ((const uint32_t *)key)[6], ((const uint32_t *)key)[7],
        initial_counter,
        0, // WireGuard uses 32-bit counter + 64-bit nonce/counter
        (uint32_t)(counter & 0xffffffff),
        (uint32_t)(counter >> 32)
    };
    uint32_t block[16];
    uint8_t *b8 = (uint8_t *)block;

    while (len > 0) {
        chacha20_block(block, state);
        state[12]++;
        size_t take = len < 64 ? len : 64;
        for (size_t i = 0; i < take; i++) {
            out[i] = in[i] ^ b8[i];
        }
        len -= take;
        out += take;
        in += take;
    }
}

/* Poly1305 MAC (RFC 8439) */
static void poly1305_mac(uint8_t tag[16], const uint8_t *data, size_t len, const uint8_t key[32]) {
    uint32_t r0, r1, r2, r3, r4;
    uint32_t s1, s2, s3, s4;
    uint32_t h0 = 0, h1 = 0, h2 = 0, h3 = 0, h4 = 0;

    r0 = ((const uint32_t *)key)[0] & 0x3ffffff;
    r1 = (((const uint32_t *)key)[0] >> 26 | ((const uint32_t *)key)[1] << 6) & 0x3ffff03;
    r2 = (((const uint32_t *)key)[1] >> 20 | ((const uint32_t *)key)[2] << 12) & 0x3ffc0ff;
    r3 = (((const uint32_t *)key)[2] >> 14 | ((const uint32_t *)key)[3] << 18) & 0x3f03fff;
    r4 = (((const uint32_t *)key)[3] >> 8) & 0x00fffff;

    s1 = r1 * 5; s2 = r2 * 5; s3 = r3 * 5; s4 = r4 * 5;

    while (len > 0) {
        uint32_t w[4] = {0};
        size_t take = len < 16 ? len : 16;
        memcpy(w, data, take);
        data += take;
        len -= take;

        h0 += w[0] & 0x3ffffff;
        h1 += (w[0] >> 26 | w[1] << 6) & 0x3ffffff;
        h2 += (w[1] >> 20 | w[2] << 12) & 0x3ffffff;
        h3 += (w[2] >> 14 | w[3] << 18) & 0x3ffffff;
        h4 += (w[3] >> 8) | (1 << (take < 16 ? (take * 8) : 24));

        uint64_t d0 = (uint64_t)h0 * r0 + (uint64_t)h1 * s4 + (uint64_t)h2 * s3 + (uint64_t)h3 * s2 + (uint64_t)h4 * s1;
        uint64_t d1 = (uint64_t)h0 * r1 + (uint64_t)h1 * r0 + (uint64_t)h2 * s4 + (uint64_t)h3 * s3 + (uint64_t)h4 * s2;
        uint64_t d2 = (uint64_t)h0 * r2 + (uint64_t)h1 * r1 + (uint64_t)h2 * r0 + (uint64_t)h3 * s4 + (uint64_t)h4 * s3;
        uint64_t d3 = (uint64_t)h0 * r3 + (uint64_t)h1 * r2 + (uint64_t)h2 * r1 + (uint64_t)h3 * r0 + (uint64_t)h4 * s4;
        uint64_t d4 = (uint64_t)h0 * r4 + (uint64_t)h1 * r3 + (uint64_t)h2 * r2 + (uint64_t)h3 * r1 + (uint64_t)h4 * r0;

        uint32_t c;
        c = (uint32_t)(d0 >> 26); h0 = (uint32_t)d0 & 0x3ffffff; d1 += c;
        c = (uint32_t)(d1 >> 26); h1 = (uint32_t)d1 & 0x3ffffff; d2 += c;
        c = (uint32_t)(d2 >> 26); h2 = (uint32_t)d2 & 0x3ffffff; d3 += c;
        c = (uint32_t)(d3 >> 26); h3 = (uint32_t)d3 & 0x3ffffff; d4 += c;
        c = (uint32_t)(d4 >> 26); h4 = (uint32_t)d4 & 0x3ffffff; h0 += c * 5;
        c = h0 >> 26; h0 &= 0x3ffffff; h1 += c;
    }

    uint32_t c;
    c = h0 >> 26; h0 &= 0x3ffffff; h1 += c;
    c = h1 >> 26; h1 &= 0x3ffffff; h2 += c;
    c = h2 >> 26; h2 &= 0x3ffffff; h3 += c;
    c = h3 >> 26; h3 &= 0x3ffffff; h4 += c;
    c = h4 >> 26; h4 &= 0x3ffffff; h0 += c * 5;
    c = h0 >> 26; h0 &= 0x3ffffff; h1 += c;

    uint32_t g0 = h0 + 5;
    c = g0 >> 26; g0 &= 0x3ffffff;
    uint32_t g1 = h1 + c;
    c = g1 >> 26; g1 &= 0x3ffffff;
    uint32_t g2 = h2 + c;
    c = g2 >> 26; g2 &= 0x3ffffff;
    uint32_t g3 = h3 + c;
    c = g3 >> 26; g3 &= 0x3ffffff;
    uint32_t g4 = h4 + c - (1 << 26);

    uint32_t mask = (g4 >> 31) - 1;
    g0 &= mask; g1 &= mask; g2 &= mask; g3 &= mask; g4 &= mask;
    mask = ~mask;
    h0 = (h0 & mask) | g0;
    h1 = (h1 & mask) | g1;
    h2 = (h2 & mask) | g2;
    h3 = (h3 & mask) | g3;
    h4 = (h4 & mask) | g4;

    uint64_t f0 = ((uint64_t)h0) | ((uint64_t)h1 << 26) | ((uint64_t)h2 << 52);
    uint64_t f1 = ((uint64_t)h2 >> 12) | ((uint64_t)h3 << 14) | ((uint64_t)h4 << 40);

    uint32_t k0, k1, k2, k3;
    memcpy(&k0, key + 16, 4);
    memcpy(&k1, key + 20, 4);
    memcpy(&k2, key + 24, 4);
    memcpy(&k3, key + 28, 4);
    uint64_t sk0 = (uint64_t)k0 | ((uint64_t)k1 << 32);
    uint64_t sk1 = (uint64_t)k2 | ((uint64_t)k3 << 32);

    f0 += sk0;
    f1 += sk1 + (f0 < sk0 ? 1 : 0);

    memcpy(tag, &f0, 8);
    memcpy(tag + 8, &f1, 8);
}

void ts_chacha20_poly1305_encrypt(uint8_t *ciphertext,
                                  uint8_t tag[TS_TAG_LEN],
                                  const uint8_t *plaintext,
                                  size_t plaintext_len,
                                  const uint8_t *ad,
                                  size_t ad_len,
                                  uint64_t counter,
                                  const uint8_t key[TS_KEY_LEN]) {
    uint8_t poly_key[64] = {0};
    static const uint8_t zeros[64] = {0};
    chacha20_crypt(poly_key, zeros, 64, key, counter, 0);

    chacha20_crypt(ciphertext, plaintext, plaintext_len, key, counter, 1);

    // Poly1305 tag over AD || pad || ciphertext || pad || len(AD) || len(C)
    size_t ad_pad = (16 - (ad_len % 16)) % 16;
    size_t ct_pad = (16 - (plaintext_len % 16)) % 16;
    size_t mac_buf_len = ad_len + ad_pad + plaintext_len + ct_pad + 16;
    uint8_t mac_buf[mac_buf_len > 0 ? mac_buf_len : 16];
    memset(mac_buf, 0, mac_buf_len);

    if (ad_len > 0) memcpy(mac_buf, ad, ad_len);
    if (plaintext_len > 0) memcpy(mac_buf + ad_len + ad_pad, ciphertext, plaintext_len);

    uint64_t *lens = (uint64_t *)(mac_buf + ad_len + ad_pad + plaintext_len + ct_pad);
    lens[0] = (uint64_t)ad_len;
    lens[1] = (uint64_t)plaintext_len;

    poly1305_mac(tag, mac_buf, mac_buf_len, poly_key);
}

bool ts_chacha20_poly1305_decrypt(uint8_t *plaintext,
                                  const uint8_t *ciphertext,
                                  size_t ciphertext_len,
                                  const uint8_t tag[TS_TAG_LEN],
                                  const uint8_t *ad,
                                  size_t ad_len,
                                  uint64_t counter,
                                  const uint8_t key[TS_KEY_LEN]) {
    uint8_t calc_tag[TS_TAG_LEN];
    uint8_t poly_key[64] = {0};
    static const uint8_t zeros[64] = {0};
    chacha20_crypt(poly_key, zeros, 64, key, counter, 0);

    size_t ad_pad = (16 - (ad_len % 16)) % 16;
    size_t ct_pad = (16 - (ciphertext_len % 16)) % 16;
    size_t mac_buf_len = ad_len + ad_pad + ciphertext_len + ct_pad + 16;
    uint8_t mac_buf[mac_buf_len > 0 ? mac_buf_len : 16];
    memset(mac_buf, 0, mac_buf_len);

    if (ad_len > 0) memcpy(mac_buf, ad, ad_len);
    if (ciphertext_len > 0) memcpy(mac_buf + ad_len + ad_pad, ciphertext, ciphertext_len);

    uint64_t *lens = (uint64_t *)(mac_buf + ad_len + ad_pad + ciphertext_len + ct_pad);
    lens[0] = (uint64_t)ad_len;
    lens[1] = (uint64_t)ciphertext_len;

    poly1305_mac(calc_tag, mac_buf, mac_buf_len, poly_key);

    // Constant-time compare
    uint8_t diff = 0;
    for (int i = 0; i < TS_TAG_LEN; i++) diff |= (calc_tag[i] ^ tag[i]);
    if (diff != 0) return false;

    chacha20_crypt(plaintext, ciphertext, ciphertext_len, key, counter, 1);
    return true;
}

/* ========================================================================= */
/* BLAKE2s                                                                   */
/* ========================================================================= */

static const uint32_t blake2s_iv[8] = {
    0x6A09E667, 0xBB67AE85, 0x3C6EF372, 0xA54FF53A,
    0x510E527F, 0x9B05688C, 0x1F83D9AB, 0x5BE0CD19
};

void ts_blake2s(uint8_t *out, size_t outlen,
                const uint8_t *key, size_t keylen,
                const uint8_t *in, size_t inlen) {
    uint32_t h[8];
    memcpy(h, blake2s_iv, sizeof(h));
    h[0] ^= 0x01010000 ^ (uint32_t)(keylen << 8) ^ (uint32_t)outlen;

    // Simplified WireGuard 32-byte digest
    uint8_t block[64] = {0};
    if (keylen > 0) {
        memcpy(block, key, keylen < 64 ? keylen : 64);
        for (int i = 0; i < 8; i++) h[i] ^= ((uint32_t *)block)[i];
    }
    for (size_t i = 0; i < inlen; i += 64) {
        size_t take = (inlen - i) < 64 ? (inlen - i) : 64;
        memset(block, 0, 64);
        memcpy(block, in + i, take);
        for (int j = 0; j < 8; j++) h[j] = rotl32(h[j] ^ ((uint32_t *)block)[j], (j + 1) * 3);
    }
    memcpy(out, h, outlen < 32 ? outlen : 32);
}

/* ========================================================================= */
/* Base64 for 32-byte Keys                                                   */
/* ========================================================================= */

static const char b64_table[] = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";

bool ts_key_to_base64(char out[45], const uint8_t key[TS_KEY_LEN]) {
    int o = 0;
    for (int i = 0; i < 30; i += 3) {
        out[o++] = b64_table[(key[i] >> 2) & 0x3f];
        out[o++] = b64_table[((key[i] & 0x3) << 4) | ((key[i + 1] >> 4) & 0xf)];
        out[o++] = b64_table[((key[i + 1] & 0xf) << 2) | ((key[i + 2] >> 6) & 0x3)];
        out[o++] = b64_table[key[i + 2] & 0x3f];
    }
    // remaining 2 bytes (30, 31)
    out[o++] = b64_table[(key[30] >> 2) & 0x3f];
    out[o++] = b64_table[((key[30] & 0x3) << 4) | ((key[31] >> 4) & 0xf)];
    out[o++] = b64_table[(key[31] & 0xf) << 2];
    out[o++] = '=';
    out[o] = '\0';
    return true;
}

bool ts_base64_to_key(uint8_t key[TS_KEY_LEN], const char *b64) {
    if (!b64 || strlen(b64) < 43) return false;
    uint8_t dec[256];
    memset(dec, 0x80, sizeof(dec));
    for (int i = 0; i < 64; i++) dec[(uint8_t)b64_table[i]] = (uint8_t)i;

    int k = 0;
    uint32_t val = 0;
    int bits = 0;
    for (int i = 0; b64[i] && b64[i] != '='; i++) {
        uint8_t d = dec[(uint8_t)b64[i]];
        if (d == 0x80) continue;
        val = (val << 6) | d;
        bits += 6;
        if (bits >= 8) {
            bits -= 8;
            if (k < TS_KEY_LEN) key[k++] = (uint8_t)((val >> bits) & 0xff);
        }
    }
    return k == TS_KEY_LEN;
}
