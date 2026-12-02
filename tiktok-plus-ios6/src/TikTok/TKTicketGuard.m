#import "TKTicketGuard.h"
#import "TKKeychain.h"
#import "TKUtils.h"
#import "TKCommon.h"
#import <Security/Security.h>
#include "mbedtls/ecp.h"
#include "mbedtls/ecdsa.h"
#include "mbedtls/sha256.h"
#include "mbedtls/platform_util.h"

static NSString * const TKTGuardKey=@"direct.ticket-guard.v1";
static int TKTGuardRandom(void *unused,unsigned char *out,size_t length)
{ return SecRandomCopyBytes(kSecRandomDefault,length,out)==errSecSuccess ? 0 : -1; }

@interface TKTicketGuard ()
@property (nonatomic,copy) NSString *session;
@property (nonatomic,strong) NSData *secret;
@property (nonatomic,strong) NSData *publicPoint;
@property (nonatomic,strong) NSDictionary *certificate;
- (BOOL)persist;
@end

@implementation TKTicketGuard
+ (instancetype)guardForSession:(NSString *)session
{
    if(!session.length)return nil;
    TKTicketGuard *guard=[[self alloc] init];guard.session=session;
    NSDictionary *stored=TKDict([TKUtils JSONObjectFromData:[[TKKeychain secureStringForKey:TKTGuardKey] dataUsingEncoding:NSUTF8StringEncoding]]);
    if([TKStr(stored[@"session"]) isEqualToString:session]) {
        guard.secret=[TKUtils base64Decode:TKStr(stored[@"private"])];
        guard.publicPoint=[TKUtils base64Decode:TKStr(stored[@"public"])];
        guard.certificate=TKDict(stored[@"certificate"]);
    }
    if(guard.secret.length==32 && guard.publicPoint.length==65)return guard;
    mbedtls_ecp_keypair key;mbedtls_ecp_keypair_init(&key);
    unsigned char secret[32],point[65];size_t count=0;
    int result=mbedtls_ecp_gen_key(MBEDTLS_ECP_DP_SECP256R1,&key,TKTGuardRandom,NULL);
    if(!result)result=mbedtls_mpi_write_binary(&key.MBEDTLS_PRIVATE(d),secret,sizeof(secret));
    if(!result)result=mbedtls_ecp_point_write_binary(&key.MBEDTLS_PRIVATE(grp),&key.MBEDTLS_PRIVATE(Q),MBEDTLS_ECP_PF_UNCOMPRESSED,&count,point,sizeof(point));
    if(!result && count!=65)result=-1;
    if(!result && count==65) {guard.secret=[NSData dataWithBytes:secret length:32];guard.publicPoint=[NSData dataWithBytes:point length:65];guard.certificate=nil;}
    mbedtls_platform_zeroize(secret,sizeof(secret));mbedtls_ecp_keypair_free(&key);
    return !result && [guard persist] ? guard : nil;
}
- (BOOL)persist
{
    NSDictionary *value=@{@"session":self.session,@"private":[TKUtils base64Encode:self.secret],@"public":[TKUtils base64Encode:self.publicPoint],@"certificate":self.certificate ?: @{}};
    return [TKKeychain setSecureString:[[NSString alloc] initWithData:[TKUtils JSONDataFromObject:value] encoding:NSUTF8StringEncoding] forKey:TKTGuardKey];
}
+ (void)clear { [TKKeychain setSecureString:nil forKey:TKTGuardKey]; }
- (NSDictionary *)providerHeaders
{
    if(self.secret.length!=32 || self.publicPoint.length!=65)return nil;
    return @{@"tt-ticket-guard-public-key":[TKUtils base64Encode:self.publicPoint],@"tt-ticket-guard-web-version":@"1",@"tt-ticket-guard-version":@"2",@"tt-ticket-guard-iteration-version":@"0"};
}
- (BOOL)acceptServerData:(NSString *)encoded
{
    if(!encoded.length || encoded.length>32768)return NO;
    NSDictionary *data=TKDict([TKUtils JSONObjectFromData:[TKUtils base64Decode:encoded]]);
    NSDictionary *certificate=TKDict(TKFirst(TKArr(data[@"tickets"])));
    NSString *ticket=TKStr(certificate[@"ticket"]),*stamp=TKStr(certificate[@"ts_sign"]);
    if(!ticket.length || ticket.length>8192 || ![stamp hasPrefix:@"ts.1."] || stamp.length>8192)return NO;
    NSDictionary *previous=self.certificate;
    self.certificate=@{@"ticket":ticket,@"ts_sign":stamp};
    if([self persist])return YES;
    self.certificate=previous;return NO;
}
- (NSData *)signatureForData:(NSData *)data
{
    if(self.secret.length!=32 || self.publicPoint.length!=65 || !data)return nil;
    mbedtls_ecp_keypair key;mbedtls_ecp_keypair_init(&key);
    mbedtls_ecdsa_context signer;mbedtls_ecdsa_init(&signer);
    unsigned char hash[32],signature[MBEDTLS_ECDSA_MAX_LEN];size_t count=0;
    int result=mbedtls_ecp_read_key(MBEDTLS_ECP_DP_SECP256R1,&key,self.secret.bytes,self.secret.length);
    if(!result)result=mbedtls_ecp_point_read_binary(&key.MBEDTLS_PRIVATE(grp),&key.MBEDTLS_PRIVATE(Q),self.publicPoint.bytes,self.publicPoint.length);
    if(!result)result=mbedtls_ecdsa_from_keypair(&signer,&key);
    if(!result)result=mbedtls_sha256(data.bytes,data.length,hash,0);
    if(!result)result=mbedtls_ecdsa_write_signature(&signer,MBEDTLS_MD_SHA256,hash,sizeof(hash),signature,sizeof(signature),&count,TKTGuardRandom,NULL);
    NSData *answer=!result ? [NSData dataWithBytes:signature length:count] : nil;
    mbedtls_platform_zeroize(hash,sizeof(hash));mbedtls_platform_zeroize(signature,sizeof(signature));
    mbedtls_ecdsa_free(&signer);mbedtls_ecp_keypair_free(&key);return answer;
}
- (NSDictionary *)headersForPath:(NSString *)path
{
    NSString *ticket=TKStr(self.certificate[@"ticket"]),*stamp=TKStr(self.certificate[@"ts_sign"]);
    if(!ticket.length || !stamp.length || ![path hasPrefix:@"/api/"] || [path rangeOfCharacterFromSet:[NSCharacterSet characterSetWithCharactersInString:@"?&#\r\n"]].location!=NSNotFound)return nil;
    NSNumber *time=@((long long)[[NSDate date] timeIntervalSince1970]);
    NSString *content=[NSString stringWithFormat:@"ticket=%@&path=%@&timestamp=%@",ticket,path,time];
    NSData *signature=[self signatureForData:[content dataUsingEncoding:NSUTF8StringEncoding]];
    if(!signature.length)return nil;
    NSDictionary *payload=@{@"ts_sign":stamp,@"req_content":@"ticket,path,timestamp",@"req_sign":[TKUtils base64Encode:signature],@"timestamp":time};
    NSMutableDictionary *headers=[[self providerHeaders] mutableCopy];
    headers[@"tt-ticket-guard-client-data"]=[TKUtils base64Encode:[TKUtils JSONDataFromObject:payload]];
    return headers;
}
- (NSDictionary *)diagnostics
{
    return @{@"deviceKeyAvailable":@(self.secret.length==32 && self.publicPoint.length==65),@"ticketAvailable":@(TKStr(self.certificate[@"ticket"]).length>0),@"certificateAvailable":@(TKStr(self.certificate[@"ts_sign"]).length>0)};
}
+ (BOOL)selfTest
{
    // Isolated fixture: does not read, overwrite or register the real account key.
    TKTicketGuard *guard=[[self alloc] init];
    unsigned char secret[32]={0};secret[31]=1;guard.secret=[NSData dataWithBytes:secret length:32];
    mbedtls_ecp_keypair key;mbedtls_ecp_keypair_init(&key);
    int result=mbedtls_ecp_read_key(MBEDTLS_ECP_DP_SECP256R1,&key,secret,sizeof(secret));
    if(!result)result=mbedtls_ecp_mul(&key.MBEDTLS_PRIVATE(grp),&key.MBEDTLS_PRIVATE(Q),&key.MBEDTLS_PRIVATE(d),&key.MBEDTLS_PRIVATE(grp).G,TKTGuardRandom,NULL);
    unsigned char point[65],hash[32];size_t count=0;
    if(!result)result=mbedtls_ecp_point_write_binary(&key.MBEDTLS_PRIVATE(grp),&key.MBEDTLS_PRIVATE(Q),MBEDTLS_ECP_PF_UNCOMPRESSED,&count,point,sizeof(point));
    guard.publicPoint=[NSData dataWithBytes:point length:!result ? count : 0];
    guard.certificate=@{@"ticket":@"fixture-ticket",@"ts_sign":@"ts.1.fixture"};
    NSDictionary *headers=[guard headersForPath:@"/api/commit/item/digg/"];
    NSDictionary *payload=TKDict([TKUtils JSONObjectFromData:[TKUtils base64Decode:headers[@"tt-ticket-guard-client-data"]]]);
    NSString *content=[NSString stringWithFormat:@"ticket=fixture-ticket&path=/api/commit/item/digg/&timestamp=%@",payload[@"timestamp"]];
    NSData *bytes=[content dataUsingEncoding:NSUTF8StringEncoding],*signature=[TKUtils base64Decode:payload[@"req_sign"]];
    mbedtls_ecdsa_context verifier;mbedtls_ecdsa_init(&verifier);
    if(!result)result=mbedtls_ecdsa_from_keypair(&verifier,&key);
    if(!result)result=mbedtls_sha256(bytes.bytes,bytes.length,hash,0);
    if(!result)result=mbedtls_ecdsa_read_signature(&verifier,hash,sizeof(hash),signature.bytes,signature.length);
    BOOL valid=!result && signature.length>64 && [payload[@"req_content"] isEqualToString:@"ticket,path,timestamp"] && ![guard headersForPath:@"/api/test?injected=1"] && ![guard acceptServerData:@"invalid"];
    hash[0]^=1;
    BOOL tamperedRejected=mbedtls_ecdsa_read_signature(&verifier,hash,sizeof(hash),signature.bytes,signature.length)!=0;
    mbedtls_ecdsa_free(&verifier);mbedtls_ecp_keypair_free(&key);
    mbedtls_platform_zeroize(secret,sizeof(secret));mbedtls_platform_zeroize(hash,sizeof(hash));return valid && tamperedRejected;
}
@end
