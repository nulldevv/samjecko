#import <Foundation/Foundation.h>

@interface PCArgumentItem : NSObject
@property (nonatomic, copy) NSString *name;
@property (nonatomic, copy) NSString *value;
@property (nonatomic, copy) NSString *source; // "Query", "Form", "JSON", "Multipart", "Cookie"
+ (instancetype)itemWithName:(NSString *)name value:(NSString *)value source:(NSString *)source;
@end

@interface PCRequestRecord : NSObject

@property (nonatomic, copy) NSString *recordId;
@property (nonatomic) NSTimeInterval timestamp;
@property (nonatomic) NSInteger durationMs;

@property (nonatomic, copy) NSString *appBundleId;
@property (nonatomic, copy) NSString *appName;
@property (nonatomic) NSInteger pid;
@property (nonatomic, copy) NSString *captureSource; // "Substrate Hook", "HTTP Proxy", "TLS Tunnel", "Composer"

@property (nonatomic, copy) NSString *method;
@property (nonatomic, copy) NSString *url;
@property (nonatomic, copy) NSString *scheme;
@property (nonatomic, copy) NSString *host;
@property (nonatomic) NSInteger port;
@property (nonatomic, copy) NSString *path;
@property (nonatomic, copy) NSString *queryString;

@property (nonatomic, strong) NSDictionary *requestHeaders;
@property (nonatomic, strong) NSData *requestBody;

@property (nonatomic) NSInteger statusCode;
@property (nonatomic, copy) NSString *errorText;
@property (nonatomic, strong) NSDictionary *responseHeaders;
@property (nonatomic, strong) NSData *responseBody;
@property (nonatomic, copy) NSString *mimeType;

@property (nonatomic, copy) NSString *tlsVersion;
@property (nonatomic, copy) NSString *tlsSNI;
@property (nonatomic, copy) NSString *cipherSuite;

@property (nonatomic) long long bytesSent;
@property (nonatomic) long long bytesReceived;

- (void)populateURLComponents;

// Parsed argument and value extractors
- (NSArray *)parsedQueryArguments;      // Array of PCArgumentItem
- (NSArray *)parsedBodyArguments;       // Array of PCArgumentItem (form-urlencoded, JSON flattened, multipart)
- (NSArray *)parsedCookies;             // Array of PCArgumentItem (Cookie & Set-Cookie)
- (NSArray *)discoveredLinks;           // Array of NSString URLs in request/response
- (NSString *)argumentsSummaryLine;     // Short summary of arguments for list cells

// Body formatters & exporters
- (NSString *)prettyRequestBody;
- (NSString *)prettyResponseBody;
- (NSString *)rawRequestBodyText;
- (NSString *)rawResponseBodyText;
+ (NSString *)hexDumpForData:(NSData *)data maxBytes:(NSUInteger)maxBytes;
- (NSString *)curlCommand;
- (NSString *)fullTextReport;

// Serialization
- (NSDictionary *)toDictionary;
+ (instancetype)fromDictionary:(NSDictionary *)dict;

+ (NSString *)base64EncodeData:(NSData *)data;
+ (NSData *)base64DecodeString:(NSString *)str;

@end
