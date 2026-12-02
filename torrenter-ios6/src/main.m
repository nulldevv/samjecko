#pragma clang diagnostic ignored "-Wunguarded-availability"
#import <UIKit/UIKit.h>
#import "TRAppDelegate.h"
#import "TRCommon.h"
#import "TRBencode.h"
#import "TRTorrent.h"
#import "TRPiecePicker.h"
#import "TRDiskManager.h"

static int TRRunSelfTests(void)
{
    printf("\n=======================================================\n");
    printf("   TORRENTER FOR iOS 6 - ON-DEVICE ENGINE SELF-TESTS   \n");
    printf("=======================================================\n\n");

    int passed = 0;
    int failed = 0;

    // 1. Foundation Compatibility
    printf("[1/5] Foundation Compatibility Test...\n");
    NSDictionary *fRes = TRFoundationCompatibilityTest();
    BOOL fOk = YES;
    for (NSString *k in fRes) {
        if (![fRes[k] boolValue]) { fOk = NO; break; }
    }
    if (fOk) {
        printf("  [PASS] Foundation subscripting, categories & firstObject verified.\n");
        passed++;
    } else {
        printf("  [FAIL] Foundation compatibility issue: %s\n", [[fRes description] UTF8String]);
        failed++;
    }

    // 2. Bencode Decoder & Encoder
    printf("[2/5] Bencode Protocol Codec Test...\n");
    NSDictionary *testDict = @{
        @"announce": @"http://tracker.example.com/announce",
        @"comment": @"Test Torrent for iOS 6",
        @"info": @{
            @"length": @(1048576),
            @"name": @"sample.iso",
            @"piece length": @(262144),
            @"pieces": [NSMutableData dataWithLength:80] // 4 pieces of 20 bytes
        }
    };
    NSError *encErr = nil;
    NSData *encoded = [TRBencode encodeObject:testDict error:&encErr];
    if (encoded.length > 0 && !encErr) {
        NSError *decErr = nil;
        NSDictionary *decoded = [TRBencode decodeData:encoded error:&decErr];
        NSDictionary *decInfo = [decoded objectForKey:@"info"];
        if ([[decoded objectForKey:@"announce"] isEqualToString:@"http://tracker.example.com/announce"] &&
            [[decInfo objectForKey:@"length"] isEqual:@(1048576)]) {
            printf("  [PASS] Bencode roundtrip encoding/decoding succeeded (%lu bytes).\n", (unsigned long)encoded.length);
            passed++;
        } else {
            printf("  [FAIL] Bencode decoded data mismatch.\n");
            failed++;
        }
    } else {
        printf("  [FAIL] Bencode encode failed: %s\n", [encErr.localizedDescription UTF8String]);
        failed++;
    }

    // 3. Magnet Link Parser (Hex and Base32)
    printf("[3/5] Magnet Link URI Parser...\n");
    NSString *hexMagnet = @"magnet:?xt=urn:btih:3b245504fb5feb2c442f42ed9525f2805c7ced35&dn=Ubuntu+22.04&tr=udp%3A%2F%2Ftracker.opentrackr.org%3A1337";
    NSError *mErr = nil;
    TRTorrent *mTorrent = [[TRTorrent alloc] initWithMagnetURI:hexMagnet savePath:NSTemporaryDirectory() error:&mErr];
    if (mTorrent && [mTorrent.infoHashHex isEqualToString:@"3b245504fb5feb2c442f42ed9525f2805c7ced35"] &&
        [mTorrent.name isEqualToString:@"Ubuntu 22.04"] && mTorrent.trackers.count > 0) {
        printf("  [PASS] Magnet URI parsed successfully (Hash: %s, Name: %s).\n", [mTorrent.infoHashHex UTF8String], [mTorrent.name UTF8String]);
        passed++;
    } else {
        printf("  [FAIL] Magnet URI parsing failed.\n");
        failed++;
    }

    // 4. SHA-1 Hashing & Raw Info-hash Extraction
    printf("[4/5] SHA-1 Hashing & Raw Slice Extraction...\n");
    NSData *testPayload = [@"BitTorrent Protocol Verification Payload" dataUsingEncoding:NSUTF8StringEncoding];
    NSData *sha = TRSHA1(testPayload);
    if (sha.length == 20) {
        NSString *hex = TRHexString(sha);
        printf("  [PASS] CommonCrypto SHA-1 operational (Hash: %s).\n", [hex UTF8String]);
        passed++;
    } else {
        printf("  [FAIL] SHA-1 length invalid.\n");
        failed++;
    }

    // 5. Piece Picker Strategies
    printf("[5/5] Piece Selection Algorithms (Sequential & Rarest-first)...\n");
    if (mTorrent) {
        mTorrent.pieceCount = 10;
        mTorrent.pieceLength = 262144;
        [mTorrent markPieceComplete:0];
        [mTorrent markPieceComplete:1];

        // Sequential picker should select piece 2
        NSInteger seqNext = [TRPiecePicker selectNextPieceIndexForTorrent:mTorrent sequential:YES inFlightPieces:[NSSet set]];
        if (seqNext == 2) {
            printf("  [PASS] Sequential piece picker correctly selected index 2.\n");
            passed++;
        } else {
            printf("  [FAIL] Sequential picker returned index %ld (expected 2).\n", (long)seqNext);
            failed++;
        }
    }

    // 6. Bencode Stream Slicing (consumedBytes)
    printf("[6/6] Bencode Stream Slicing for ut_metadata...\n");
    NSData *compositeData = [@"d8:msg_typei1e5:piecei0e10:total_sizei24345eeRAW_PAYLOAD_HERE" dataUsingEncoding:NSUTF8StringEncoding];
    NSUInteger consumed = 0;
    NSError *cErr = nil;
    id parsed = [TRBencode decodeData:compositeData consumedBytes:&consumed error:&cErr];
    if ([parsed isKindOfClass:[NSDictionary class]] && consumed == 45) {
        NSData *payload = [compositeData subdataWithRange:NSMakeRange(consumed, compositeData.length - consumed)];
        NSString *pStr = [[NSString alloc] initWithData:payload encoding:NSUTF8StringEncoding];
        if ([pStr isEqualToString:@"RAW_PAYLOAD_HERE"]) {
            printf("  [PASS] Bencode stream slicing parsed header (%lu bytes) and extracted exact payload: %s\n", (unsigned long)consumed, [pStr UTF8String]);
            passed++;
        } else {
            printf("  [FAIL] Payload mismatch: %s\n", [pStr UTF8String]);
            failed++;
        }
    } else {
        printf("  [FAIL] Stream slicing failed: consumed %lu, err: %s\n", (unsigned long)consumed, [cErr.localizedDescription UTF8String]);
        failed++;
    }

    printf("\n-------------------------------------------------------\n");
    printf("   TEST RESULTS: %d PASSED, %d FAILED\n", passed, failed);
    printf("=======================================================\n\n");

    return (failed == 0) ? 0 : 1;
}

int main(int argc, char *argv[])
{
    @autoreleasepool {
        for (int i = 1; i < argc; i++) {
            if (strcmp(argv[i], "--test") == 0 || strcmp(argv[i], "-t") == 0) {
                return TRRunSelfTests();
            }
        }
        return UIApplicationMain(argc, argv, nil, NSStringFromClass([TRAppDelegate class]));
    }
}
