#import "OGDeviceKey.h"
#import "OGCommon.h"
#import "TNUtils.h"
#import <Security/Security.h>

#define MBEDTLS_ALLOW_PRIVATE_ACCESS
#include "mbedtls/ecdsa.h"
#include "mbedtls/ecp.h"
#include "mbedtls/sha256.h"
#include "mbedtls/entropy.h"
#include "mbedtls/ctr_drbg.h"
#include "mbedtls/bignum.h"

// ASN.1 X.509 SubjectPublicKeyInfo prefix for NIST P-256 (secp256r1) uncompressed point (65 bytes)
static const uint8_t kOGP256SPKIPrefix[26] = {
    0x30, 0x59, 0x30, 0x13, 0x06, 0x07, 0x2A, 0x86,
    0x48, 0xCE, 0x3D, 0x02, 0x01, 0x06, 0x08, 0x2A,
    0x86, 0x48, 0xCE, 0x3D, 0x03, 0x01, 0x07, 0x03,
    0x42, 0x00
};

@interface OGDeviceKey ()
@property (nonatomic, copy, readwrite) NSString *userId;
@property (nonatomic, copy, readwrite) NSString *keyId;
@property (nonatomic, copy, readwrite) NSString *publicKey;
@property (nonatomic, copy, readwrite) NSString *privateKeyBase64Url;
@property (nonatomic, strong) NSData *privateScalarData;
@end

@implementation OGDeviceKey

+ (NSString *)base64UrlEncode:(NSData *)data
{
    if (!data.length) return @"";
    NSString *b64 = [TNUtils base64Encode:data];
    b64 = [b64 stringByReplacingOccurrencesOfString:@"+" withString:@"-"];
    b64 = [b64 stringByReplacingOccurrencesOfString:@"/" withString:@"_"];
    b64 = [b64 stringByReplacingOccurrencesOfString:@"=" withString:@""];
    return b64;
}

+ (NSData *)base64UrlDecode:(NSString *)string
{
    if (!string.length) return nil;
    NSString *s = [[string stringByReplacingOccurrencesOfString:@"-" withString:@"+"]
                   stringByReplacingOccurrencesOfString:@"_" withString:@"/"];
    while (s.length % 4) s = [s stringByAppendingString:@"="];
    return [TNUtils base64Decode:s];
}

+ (instancetype)buildWithScalar:(NSData *)scalarData pointBytes:(const uint8_t *)point65 userId:(NSString *)userId
{
    uint8_t spki[91];
    memcpy(spki, kOGP256SPKIPrefix, sizeof(kOGP256SPKIPrefix));
    memcpy(spki + sizeof(kOGP256SPKIPrefix), point65, 65);

    uint8_t keyHash[32];
    mbedtls_sha256(spki, sizeof(spki), keyHash, 0);

    OGDeviceKey *dk = [[OGDeviceKey alloc] init];
    dk.userId = userId ?: @"";
    dk.privateScalarData = scalarData;
    dk.privateKeyBase64Url = [self base64UrlEncode:scalarData];
    dk.publicKey = [self base64UrlEncode:[NSData dataWithBytes:spki length:sizeof(spki)]];
    dk.keyId = [self base64UrlEncode:[NSData dataWithBytes:keyHash length:sizeof(keyHash)]];
    return dk;
}

+ (instancetype)generateForUserId:(NSString *)userId
{
    if (!userId.length) return nil;
    mbedtls_ecdsa_context ctx;
    mbedtls_entropy_context entropy;
    mbedtls_ctr_drbg_context ctr;
    mbedtls_ecdsa_init(&ctx);
    mbedtls_entropy_init(&entropy);
    mbedtls_ctr_drbg_init(&ctr);

    OGDeviceKey *result = nil;
    const char *pers = "og-device-key-gen";
    if (mbedtls_ctr_drbg_seed(&ctr, mbedtls_entropy_func, &entropy, (const unsigned char *)pers, strlen(pers)) == 0 &&
        mbedtls_ecdsa_genkey(&ctx, MBEDTLS_ECP_DP_SECP256R1, mbedtls_ctr_drbg_random, &ctr) == 0) {
        uint8_t dBytes[32];
        uint8_t point[65];
        size_t pLen = 0;
        if (mbedtls_mpi_write_binary(&ctx.d, dBytes, sizeof(dBytes)) == 0 &&
            mbedtls_ecp_point_write_binary(&ctx.grp, &ctx.Q, MBEDTLS_ECP_PF_UNCOMPRESSED, &pLen, point, sizeof(point)) == 0 &&
            pLen == 65) {
            result = [self buildWithScalar:[NSData dataWithBytes:dBytes length:32] pointBytes:point userId:userId];
        }
        memset(dBytes, 0, sizeof(dBytes));
    }
    mbedtls_ctr_drbg_free(&ctr);
    mbedtls_entropy_free(&entropy);
    mbedtls_ecdsa_free(&ctx);
    return result;
}

+ (instancetype)keyFromStoredPrivateKey:(NSString *)privateKeyBase64Url userId:(NSString *)userId
{
    if (!privateKeyBase64Url.length || !userId.length) return nil;
    NSData *scalar = [self base64UrlDecode:privateKeyBase64Url];
    if (scalar.length != 32) return nil;

    mbedtls_ecp_group grp;
    mbedtls_mpi d;
    mbedtls_ecp_point Q;
    mbedtls_entropy_context entropy;
    mbedtls_ctr_drbg_context ctr;
    mbedtls_ecp_group_init(&grp);
    mbedtls_mpi_init(&d);
    mbedtls_ecp_point_init(&Q);
    mbedtls_entropy_init(&entropy);
    mbedtls_ctr_drbg_init(&ctr);

    OGDeviceKey *result = nil;
    const char *pers = "og-device-key-load";
    if (mbedtls_ctr_drbg_seed(&ctr, mbedtls_entropy_func, &entropy, (const unsigned char *)pers, strlen(pers)) == 0 &&
        mbedtls_ecp_group_load(&grp, MBEDTLS_ECP_DP_SECP256R1) == 0 &&
        mbedtls_mpi_read_binary(&d, scalar.bytes, scalar.length) == 0 &&
        mbedtls_ecp_check_privkey(&grp, &d) == 0 &&
        mbedtls_ecp_mul(&grp, &Q, &d, &grp.G, mbedtls_ctr_drbg_random, &ctr) == 0) {
        uint8_t point[65];
        size_t pLen = 0;
        if (mbedtls_ecp_point_write_binary(&grp, &Q, MBEDTLS_ECP_PF_UNCOMPRESSED, &pLen, point, sizeof(point)) == 0 && pLen == 65) {
            result = [self buildWithScalar:scalar pointBytes:point userId:userId];
        }
    }
    mbedtls_ctr_drbg_free(&ctr);
    mbedtls_entropy_free(&entropy);
    mbedtls_ecp_point_free(&Q);
    mbedtls_mpi_free(&d);
    mbedtls_ecp_group_free(&grp);
    return result;
}

- (NSString *)signMessage:(NSString *)message
{
    if (!message || self.privateScalarData.length != 32) return nil;
    NSData *msgBytes = [message dataUsingEncoding:NSUTF8StringEncoding];
    uint8_t hash[32];
    mbedtls_sha256(msgBytes.bytes, msgBytes.length, hash, 0);

    mbedtls_ecdsa_context ctx;
    mbedtls_entropy_context entropy;
    mbedtls_ctr_drbg_context ctr;
    mbedtls_ecdsa_init(&ctx);
    mbedtls_entropy_init(&entropy);
    mbedtls_ctr_drbg_init(&ctr);

    NSString *sigB64 = nil;
    const char *pers = "og-device-sign";
    if (mbedtls_ctr_drbg_seed(&ctr, mbedtls_entropy_func, &entropy, (const unsigned char *)pers, strlen(pers)) == 0 &&
        mbedtls_ecp_group_load(&ctx.grp, MBEDTLS_ECP_DP_SECP256R1) == 0 &&
        mbedtls_mpi_read_binary(&ctx.d, self.privateScalarData.bytes, self.privateScalarData.length) == 0) {
        uint8_t derSig[MBEDTLS_ECDSA_MAX_LEN];
        size_t sigLen = 0;
        if (mbedtls_ecdsa_write_signature(&ctx, MBEDTLS_MD_SHA256, hash, sizeof(hash),
                                          derSig, sizeof(derSig), &sigLen,
                                          mbedtls_ctr_drbg_random, &ctr) == 0) {
            sigB64 = [OGDeviceKey base64UrlEncode:[NSData dataWithBytes:derSig length:sigLen]];
        }
    }

    mbedtls_ctr_drbg_free(&ctr);
    mbedtls_entropy_free(&entropy);
    mbedtls_ecdsa_free(&ctx);
    return sigB64;
}

- (NSString *)registrationSignatureForAndroidId:(NSString *)androidId challenge:(NSString *)challenge
{
    NSString *canonical = [NSString stringWithFormat:@"%@|%@|%@|%@|%@",
                           self.userId, self.keyId, self.publicKey, androidId ?: @"", challenge ?: @""];
    return [self signMessage:canonical];
}

- (NSDictionary *)uploadHeadersForAndroidId:(NSString *)androidId body:(NSData *)body timestampMs:(unsigned long long)timestampMs
{
    uint8_t nonceBytes[32];
    if (SecRandomCopyBytes(kSecRandomDefault, sizeof(nonceBytes), nonceBytes) != 0) {
        for (size_t i = 0; i < sizeof(nonceBytes); i++) nonceBytes[i] = (uint8_t)arc4random_uniform(256);
    }
    NSString *nonce = [OGDeviceKey base64UrlEncode:[NSData dataWithBytes:nonceBytes length:sizeof(nonceBytes)]];
    uint8_t bodyHashBytes[32];
    mbedtls_sha256(body ? body.bytes : (const uint8_t *)"", body.length, bodyHashBytes, 0);
    NSString *bodyHash = [OGDeviceKey base64UrlEncode:[NSData dataWithBytes:bodyHashBytes length:sizeof(bodyHashBytes)]];
    NSString *ts = [NSString stringWithFormat:@"%llu", timestampMs];

    NSString *canonical = [NSString stringWithFormat:@"%@|%@|%@|%@|%@",
                           bodyHash, ts, self.userId, androidId ?: @"", nonce];
    NSString *sig = [self signMessage:canonical] ?: @"";
    return @{
        @"X-Key-Id": self.keyId ?: @"",
        @"X-Sig": sig,
        @"X-Timestamp": ts,
        @"X-Nonce": nonce
    };
}

@end
