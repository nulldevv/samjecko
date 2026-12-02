// NKNet - TLS 1.2 networking for iOS 6 (the system stack only speaks TLS 1.0, which today's servers refuse).
// Thin wrapper over the vendored mbedTLS based TNHTTPRequest. All calls are blocking: use from a background queue
// unless stated otherwise.
#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

// Result of a request. `error` is set for transport errors only (HTTP error statuses come back in `status`).
@interface NKResponse : NSObject
@property (nonatomic) NSInteger status;
@property (nonatomic, strong) NSData *body;
@property (nonatomic, strong) NSDictionary *headers;      // lowercase names
@property (nonatomic, strong) NSArray *setCookies;
@property (nonatomic, strong) NSError *error;
@property (nonatomic, strong) NSURL *finalURL;
- (id)json;                                              // parsed body or nil
- (NSString *)text;
@end

NKResponse *NKRequest(NSString *method, NSString *url, NSDictionary *headers, NSData *body, NSTimeInterval timeout);
NKResponse *NKGet(NSString *url, NSDictionary *headers);
NKResponse *NKPostForm(NSString *url, NSDictionary *headers, NSDictionary *fields);
NKResponse *NKPostJSON(NSString *url, NSDictionary *headers, id object);

// Streams the body to `onData` (decoded bytes). Returns status/error in the response (body is nil).
NKResponse *NKStream(NSString *url, NSDictionary *headers, void (^onData)(NSData *chunk));

// Drop-in for +[NSURLConnection sendSynchronousRequest:returningResponse:error:]
NSData *NKSyncRequest(NSURLRequest *req, id *outResp, NSError **outErr);

// Async helpers (completion on the main queue)
void NKAsync(NKResponse *(^work)(void), void (^done)(NKResponse *r));
void NKImage(NSString *url, void (^done)(UIImage *img));

NSString *NKURLEncode(NSString *s);
NSString *NKFormEncode(NSDictionary *fields);
NSString *NKBase64(NSData *d);

// Self test: when /var/mobile/nk_selftest_<name> exists at launch, runs `tests` and writes
// /var/mobile/nk_selftest_<name>.log (used to verify real network behaviour on a device without a UI).
void NKSelfTestIfRequested(NSString *name, void (^tests)(void (^log)(NSString *line)));
