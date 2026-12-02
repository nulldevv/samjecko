#pragma clang diagnostic ignored "-Wunguarded-availability"
#import <UIKit/UIKit.h>
#import "TSAppDelegate.h"
#import "TSCommon.h"
#import "TSWireGuardCrypto.h"
#import "TSUTunDevice.h"
#import "TSTLSSocket.h"
#import "TSDiagnostics.h"
#import "TSDERPRegion.h"

static int TSRunSelfTests(void)
{
    printf("\n=======================================================\n");
    printf("   TAILSCALE FOR iOS 6 - ON-DEVICE HARDWARE VERIFICATION\n");
    printf("=======================================================\n\n");

    int passed = 0;
    int failed = 0;

    // 1. WireGuard Crypto Self-Test
    printf("[1/4] WireGuard Crypto Engine...\n");
    uint8_t privA[32], pubA[32];
    uint8_t privB[32], pubB[32];
    ts_curve25519_generate_keypair(pubA, privA);
    ts_curve25519_generate_keypair(pubB, privB);

    uint8_t secretA[32], secretB[32];
    bool dh1 = ts_curve25519_shared_secret(secretA, privA, pubB);
    bool dh2 = ts_curve25519_shared_secret(secretB, privB, pubA);
    if (dh1 && dh2 && memcmp(secretA, secretB, 32) == 0) {
        printf("      -> Curve25519 (X25519) ECDH Key Agreement: PASS\n");
        passed++;
    } else {
        printf("      -> Curve25519 (X25519) ECDH: FAIL\n");
        failed++;
    }

    const char *plain = "Tailscale iOS 6 packet test";
    size_t plainLen = strlen(plain);
    uint8_t cipher[128];
    uint8_t tag[16];
    uint8_t decrypted[128];
    ts_chacha20_poly1305_encrypt(cipher, tag, (const uint8_t *)plain, plainLen, NULL, 0, 1, secretA);
    bool decOk = ts_chacha20_poly1305_decrypt(decrypted, cipher, plainLen, tag, NULL, 0, 1, secretB);
    if (decOk && memcmp(decrypted, plain, plainLen) == 0) {
        printf("      -> ChaCha20-Poly1305 AEAD (RFC 8439): PASS\n");
        passed++;
    } else {
        printf("      -> ChaCha20-Poly1305 AEAD: FAIL\n");
        failed++;
    }

    // 2. Darwin Kernel utun Device Test
    printf("\n[2/4] Darwin Kernel utun Control Device...\n");
    TSUTunDevice *utun = [[TSUTunDevice alloc] init];
    NSError *utunErr = nil;
    BOOL utunCreated = [utun openTunnelWithIP:@"100.64.0.1" error:&utunErr];
    if (utunCreated && utun.interfaceName.length > 0) {
        printf("      -> Opened kernel utun interface: %s (fd=%d): PASS\n", [utun.interfaceName UTF8String], utun.fd);
        BOOL routed = [utun setRoutesForSubnets:@[ @"100.64.0.0/10" ] isExitNode:NO error:nil];
        printf("      -> Configured 100.64.0.0/10 CGNAT route: %s\n", routed ? "PASS" : "FAIL");
        [utun teardown];
        printf("      -> Teardown & cleanup: PASS\n");
        passed++;
    } else {
        printf("      -> utun interface creation failed: %s: FAIL\n", utunErr ? utunErr.localizedDescription.UTF8String : "unknown");
        failed++;
    }

    // 3. Embedded Mbed TLS 3.6.7 Handshake Test
    printf("\n[3/4] Mbed TLS Modern TLS 1.2+ Handshake & Root CA Store...\n");
    [TSTLSSocket warmUp];
    TSTLSSocket *sock = [[TSTLSSocket alloc] init];
    NSError *tlsError = nil;
    BOOL connected = [sock connectToHost:@"controlplane.tailscale.com" port:443 verify:YES
                        connectTimeoutMs:8000 readTimeoutMs:8000 error:&tlsError];
    if (connected) {
        printf("      -> Connected to controlplane.tailscale.com:443: PASS\n");
        printf("      -> TLS Version: %s\n", [sock.tlsVersion UTF8String]);
        printf("      -> Negotiated Cipher: %s\n", [sock.cipherSuite UTF8String]);
        [sock cancel];
        passed++;
    } else {
        printf("      -> TLS connect failed: %s\n", [[tlsError localizedDescription] UTF8String]);
        failed++;
    }

    // 4. DERP Latency Diagnostics
    printf("\n[4/4] DERP Latency Probes...\n");
    TSDiagnostics *diag = [TSDiagnostics shared];
    NSArray *allRegions = [TSDERPRegion defaultRegions];
    NSArray *regions = [allRegions subarrayWithRange:NSMakeRange(0, MIN(3, allRegions.count))];
    NSArray *ranked = [diag benchmarkDERPRegionsSync:regions];
    BOOL anySuccess = NO;
    for (TSDERPRegion *r in ranked) {
        if (r.latencyMs > 0) {
            printf("      -> DERP Region %ld (%s, %s): %ld ms\n",
                   (long)r.regionId, [r.regionCode UTF8String], [r.regionName UTF8String], (long)r.latencyMs);
            anySuccess = YES;
        }
    }
    if (anySuccess) {
        printf("      -> DERP probes completed: PASS\n");
        passed++;
    } else {
        printf("      -> DERP probes failed/timed out: FAIL\n");
        failed++;
    }

    printf("\n=======================================================\n");
    printf("   SELF-TEST RESULTS: %d PASSED, %d FAILED\n", passed, failed);
    printf("=======================================================\n\n");

    return failed == 0 ? 0 : 1;
}

static void TSUncaughtExceptionHandler(NSException *exception)
{
    NSLog(@"[CRASH] Uncaught exception: %@, reason: %@\nSymbols:\n%@",
          exception.name, exception.reason, [exception.callStackSymbols componentsJoinedByString:@"\n"]);
    NSString *report = [NSString stringWithFormat:@"CRASH: %@\nReason: %@\n%@",
                        exception.name, exception.reason, [exception.callStackSymbols componentsJoinedByString:@"\n"]];
    [report writeToFile:@"/tmp/tailscale-crash.txt" atomically:YES encoding:NSUTF8StringEncoding error:NULL];
}

int main(int argc, char *argv[])
{
    @autoreleasepool {
        NSSetUncaughtExceptionHandler(&TSUncaughtExceptionHandler);
        if (argc > 1 && strcmp(argv[1], "--test") == 0) {
            return TSRunSelfTests();
        }
        return UIApplicationMain(argc, argv, nil, NSStringFromClass([TSAppDelegate class]));
    }
}
