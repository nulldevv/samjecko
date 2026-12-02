#import <Foundation/Foundation.h>

@interface OGDeviceKey : NSObject

@property (nonatomic, readonly, copy) NSString *userId;
@property (nonatomic, readonly, copy) NSString *keyId;
@property (nonatomic, readonly, copy) NSString *publicKey;
@property (nonatomic, readonly, copy) NSString *privateKeyBase64Url;

+ (instancetype)generateForUserId:(NSString *)userId;
+ (instancetype)keyFromStoredPrivateKey:(NSString *)privateKeyBase64Url userId:(NSString *)userId;

+ (NSString *)base64UrlEncode:(NSData *)data;
+ (NSData *)base64UrlDecode:(NSString *)string;

- (NSString *)registrationSignatureForAndroidId:(NSString *)androidId challenge:(NSString *)challenge;
- (NSDictionary *)uploadHeadersForAndroidId:(NSString *)androidId body:(NSData *)body timestampMs:(unsigned long long)timestampMs;

@end
