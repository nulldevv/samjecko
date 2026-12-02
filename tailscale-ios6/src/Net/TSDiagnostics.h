#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import "TSDERPRegion.h"

typedef void (^TSPingProgressBlock)(NSInteger seq, NSInteger latencyMs, NSString *details);
typedef void (^TSPingSummaryBlock)(NSInteger sent, NSInteger received, NSInteger minMs, NSInteger avgMs, NSInteger maxMs);

typedef void (^TSPortScanResultBlock)(NSInteger port, NSString *service, BOOL isOpen, NSInteger latencyMs);
typedef void (^TSPortScanCompleteBlock)(NSArray *openPorts);

typedef void (^TSDERPBenchmarkProgressBlock)(TSDERPRegion *region, NSInteger index, NSInteger total);
typedef void (^TSDERPBenchmarkCompleteBlock)(NSArray *rankedRegions);

@interface TSDiagnostics : NSObject

+ (instancetype)shared;

// Ping
- (void)pingHost:(NSString *)host port:(int)port count:(NSInteger)count
        progress:(TSPingProgressBlock)progress
        summary:(TSPingSummaryBlock)summary;
- (void)cancelPing;

// Port scan
- (void)scanHost:(NSString *)host ports:(NSArray *)ports
        onResult:(TSPortScanResultBlock)onResult
      onComplete:(TSPortScanCompleteBlock)onComplete;
- (void)cancelPortScan;

// DERP Benchmark
- (NSArray *)benchmarkDERPRegionsSync:(NSArray *)regions;
- (void)benchmarkDERPRegions:(NSArray *)regions
                    progress:(TSDERPBenchmarkProgressBlock)progress
                  completion:(TSDERPBenchmarkCompleteBlock)completion;
- (void)cancelDERPBenchmark;

// WireGuard config & QR
+ (NSString *)generateWireGuardConfigWithClientIP:(NSString *)clientIP
                                        clientKey:(NSString *)clientKey
                                        peerKey:(NSString *)peerKey
                                         endpoint:(NSString *)endpoint
                                       allowedIPs:(NSString *)allowedIPs
                                              dns:(NSString *)dns;

+ (UIImage *)generateQRCodeImageForString:(NSString *)string pixelSize:(CGFloat)pixelSize;

@end
