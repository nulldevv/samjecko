#import <Foundation/Foundation.h>

typedef void (^STNHTTPCompletion)(NSInteger status, NSData *body, NSDictionary *headers, NSError *error);
typedef void (^STNJSONCompletion)(id json, NSInteger status, NSError *error);

// A running request of STNHTTP. After -cancel the completion block is never called.
@interface STNHTTPTask : NSObject
@property (atomic, readonly) BOOL isCancelled;
@property (atomic, copy) dispatch_block_t cancelBlock;   // for chained requests: called by -cancel (once)
- (void)cancel;
@end

// Convenience layer over STNHTTPRequest for API calls: redirects are followed, GET requests are tried a second
// time after a network error, completion blocks run on the main thread.
@interface STNHTTP : NSObject

+ (STNHTTPTask *)request:(NSString *)method url:(NSString *)url headers:(NSDictionary *)headers body:(NSData *)body
                retries:(NSInteger)retries completion:(STNHTTPCompletion)completion;

+ (STNHTTPTask *)get:(NSString *)url headers:(NSDictionary *)headers completion:(STNHTTPCompletion)completion;

// JSON answers. `error` is set for network errors, for statuses >= 400 (code = the status, message from the body
// when it has one) and for bodies that are not JSON; `json` is passed even with an error when the body parsed.
+ (STNHTTPTask *)getJSON:(NSString *)url headers:(NSDictionary *)headers completion:(STNJSONCompletion)completion;
+ (STNHTTPTask *)postJSON:(NSString *)url headers:(NSDictionary *)headers object:(id)object retries:(NSInteger)retries
              completion:(STNJSONCompletion)completion;
+ (STNHTTPTask *)postForm:(NSString *)url fields:(NSDictionary *)fields completion:(STNJSONCompletion)completion;

@end
