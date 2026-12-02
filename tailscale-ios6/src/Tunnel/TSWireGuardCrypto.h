#ifndef TS_WIREGUARD_CRYPTO_H
#define TS_WIREGUARD_CRYPTO_H

#include <stdint.h>
#include <stddef.h>
#include <stdbool.h>

#define TS_KEY_LEN 32
#define TS_TAG_LEN 16

#ifdef __cplusplus
extern "C" {
#endif

/* Curve25519 / X25519 */
void ts_curve25519_generate_keypair(uint8_t public_key[TS_KEY_LEN], uint8_t private_key[TS_KEY_LEN]);
bool ts_curve25519_shared_secret(uint8_t shared_secret[TS_KEY_LEN],
                                 const uint8_t private_key[TS_KEY_LEN],
                                 const uint8_t peer_public_key[TS_KEY_LEN]);

/* ChaCha20-Poly1305 AEAD (RFC 8439) */
void ts_chacha20_poly1305_encrypt(uint8_t *ciphertext,
                                  uint8_t tag[TS_TAG_LEN],
                                  const uint8_t *plaintext,
                                  size_t plaintext_len,
                                  const uint8_t *ad,
                                  size_t ad_len,
                                  uint64_t counter,
                                  const uint8_t key[TS_KEY_LEN]);

bool ts_chacha20_poly1305_decrypt(uint8_t *plaintext,
                                  const uint8_t *ciphertext,
                                  size_t ciphertext_len,
                                  const uint8_t tag[TS_TAG_LEN],
                                  const uint8_t *ad,
                                  size_t ad_len,
                                  uint64_t counter,
                                  const uint8_t key[TS_KEY_LEN]);

/* BLAKE2s (256-bit) */
void ts_blake2s(uint8_t *out, size_t outlen,
                const uint8_t *key, size_t keylen,
                const uint8_t *in, size_t inlen);

/* Base64 encoding/decoding for WireGuard 32-byte keys */
bool ts_key_to_base64(char out[45], const uint8_t key[TS_KEY_LEN]);
bool ts_base64_to_key(uint8_t key[TS_KEY_LEN], const char *b64);

#ifdef __cplusplus
}
#endif

#endif /* TS_WIREGUARD_CRYPTO_H */
