#import <Foundation/Foundation.h>

// A device-local P-256 key and the server's certificate for this exact session.
// No browser private keys, remote signing service or exported credentials.
@interface TKTicketGuard : NSObject
+ (instancetype)guardForSession:(NSString *)session;
+ (void)clear;
+ (BOOL)selfTest;
- (NSDictionary *)providerHeaders;
- (BOOL)acceptServerData:(NSString *)encoded;
- (NSDictionary *)headersForPath:(NSString *)path;
- (NSDictionary *)diagnostics;
@end
