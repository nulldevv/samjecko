#import <Foundation/Foundation.h>

typedef void (^PCHTTPHeadersBlock)(NSInteger status, NSDictionary *headers);
typedef void (^PCHTTPDataBlock)(NSData *chunk);
typedef void (^PCHTTPCompleteBlock)(NSInteger status, NSData *body, NSError *error);

@interface PCHTTPRequest : NSObject

@property (nonatomic, copy) NSString *method;
@property (nonatomic, copy) NSString *host;
@property (nonatomic) NSInteger port;
@property (nonatomic, copy) NSString *path;
@property (nonatomic, strong) NSDictionary *headers;
@property (nonatomic, strong) NSData *body;
@property (nonatomic) NSTimeInterval connectTimeout;
@property (nonatomic) NSTimeInterval readTimeout;
@property (nonatomic) BOOL verifyTLS;
@property (nonatomic) BOOL secure;
@property (nonatomic) BOOL streamBody;

@property (nonatomic, copy) PCHTTPHeadersBlock onHeaders;
@property (nonatomic, copy) PCHTTPDataBlock onData;
@property (nonatomic, copy) PCHTTPCompleteBlock onComplete;

@property (nonatomic, readonly) NSInteger statusCode;
@property (nonatomic, readonly) NSDictionary *responseHeaders;
@property (nonatomic, readonly) NSString *tlsInfo;
@property (nonatomic, readonly) NSString *tlsVersion;
@property (nonatomic, readonly) NSString *cipherSuite;
@property (nonatomic, readonly) BOOL isCancelled;
@property (nonatomic, readonly) BOOL isFinished;

+ (instancetype)requestWithMethod:(NSString *)method host:(NSString *)host path:(NSString *)path;
- (void)start;
- (void)cancel;

@end
