#import "S6DeviceAuth.h"
#import "S6Session.h"
#import "S6Tokens.h"
#import "S6Utils.h"
#import "S6Common.h"

@interface S6DeviceAuth ()
@property (atomic) S6DeviceAuthState state;
@property (atomic, copy) NSString *userCode;
@property (atomic, strong) NSURL *verificationURL;
@property (atomic, strong) NSDate *expiresAt;
@property (atomic, strong) NSError *error;
@property (atomic) NSUInteger generation;
@property (nonatomic, copy) NSString *deviceCode;
@property (nonatomic) NSTimeInterval interval;
@end

@interface S6DeviceAuthProbe : S6DeviceAuth
@property (nonatomic, strong) NSDictionary *reply;
@property (nonatomic) NSInteger replyStatus;
@property (nonatomic) NSUInteger requests;
@property (nonatomic) NSUInteger scheduled;
@end

@implementation S6DeviceAuth {
    dispatch_queue_t _queue;
}

- (instancetype)init
{
    if ((self = [super init])) {
        _queue = dispatch_queue_create("com.ios6.sixify.device-auth", DISPATCH_QUEUE_SERIAL);
    }
    return self;
}


- (void)changed:(NSUInteger)generation
{
    S6Main(^{ if (self.generation == generation && self.onChange) self.onChange(); });
}

- (void)fail:(NSString *)message generation:(NSUInteger)generation
{
    if (self.generation != generation) return;
    self.error = S6MakeError(S6ErrorAuth, message);
    self.deviceCode = nil;
    self.state = S6DeviceAuthFailed;
    [self changed:generation];
}

- (void)cancel
{
    self.generation++;
    self.state = S6DeviceAuthIdle;
    // The worker may be finishing a request. A new generation cannot consume its reply.
    dispatch_async(_queue, ^{ self.deviceCode = nil; });
}

- (NSDictionary *)post:(NSString *)url values:(NSDictionary *)values status:(NSInteger *)status error:(NSError **)error
{
    NSMutableArray *parts = [NSMutableArray array];
    for (NSString *key in values) [parts addObject:[NSString stringWithFormat:@"%@=%@", [S6Utils urlEncode:key], [S6Utils urlEncode:values[key]]]];
    NSData *body = [[parts componentsJoinedByString:@"&"] dataUsingEncoding:NSUTF8StringEncoding];
    NSData *data = S6SyncRequest(@"POST", url, @{@"Content-Type":@"application/x-www-form-urlencoded", @"Accept":@"application/json"}, body, status, NULL, error);
    return data ? S6Dict([S6Utils JSONObjectFromData:data]) : nil;
}

- (void)start
{
    NSUInteger generation = ++self.generation;
    self.error = nil;self.userCode = nil;self.verificationURL = nil;self.expiresAt = nil;
    self.state = S6DeviceAuthRequesting;[self changed:generation];
    dispatch_async(_queue, ^{
        if (self.generation != generation) return;
        NSError *error = nil;NSInteger status = 0;
        NSString *scopes = @"streaming user-read-private user-read-email playlist-read-private playlist-read-collaborative playlist-modify-public playlist-modify-private user-library-read user-library-modify user-follow-read user-follow-modify user-top-read user-read-recently-played user-read-playback-state user-modify-playback-state user-read-currently-playing user-read-playback-position app-remote-control ugc-image-upload";
        NSDictionary *reply = [self post:@"https://accounts.spotify.com/oauth2/device/authorize" values:@{@"client_id":S6ClientId, @"scope":scopes} status:&status error:&error];
        if (self.generation != generation) return;
        if (status != 200 || !reply) {
            [self fail:error.localizedDescription ?: L(@"Spotify could not create a login code. Try again later or use Spotify Connect.") generation:generation];return;
        }
        NSString *code = S6Str(reply[@"user_code"]), *deviceCode = S6Str(reply[@"device_code"]);
        NSURL *url = [NSURL URLWithString:S6Str(reply[@"verification_uri"]) ?: @""];
        NSString *host = url.host.lowercaseString;
        NSInteger lifetime = S6Int(reply[@"expires_in"]);
        NSCharacterSet *allowed = [NSCharacterSet characterSetWithCharactersInString:@"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-"];
        BOOL valid = code.length >= 4 && code.length <= 16 && [code rangeOfCharacterFromSet:allowed.invertedSet].location == NSNotFound;
        if (!valid || !deviceCode.length || lifetime <= 0 || lifetime > 86400 || ![url.scheme.lowercaseString isEqualToString:@"https"] ||
            !([host isEqualToString:@"spotify.com"] || [host isEqualToString:@"www.spotify.com"] || [host isEqualToString:@"accounts.spotify.com"]) || ![url.path isEqualToString:@"/pair"]) {
            [self fail:L(@"Spotify returned an invalid login code. Request a new one.") generation:generation];return;
        }
        self.deviceCode = deviceCode;self.userCode = code;self.verificationURL = url;
        self.expiresAt = [NSDate dateWithTimeIntervalSinceNow:lifetime];
        self.interval = MAX(5, S6Int(reply[@"interval"]));
        self.state = S6DeviceAuthWaiting;[self changed:generation];[self schedulePoll:generation];
    });
}

- (void)schedulePoll:(NSUInteger)generation
{
    __weak S6DeviceAuth *weakSelf = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(self.interval * NSEC_PER_SEC)), _queue, ^{ [weakSelf poll:generation]; });
}

- (void)poll:(NSUInteger)generation
{
    if (self.generation != generation || self.state != S6DeviceAuthWaiting) return;
    if (self.expiresAt.timeIntervalSinceNow <= 0) { [self fail:L(@"This login code has expired. Request a new code.") generation:generation];return; }
    NSInteger status = 0;NSError *error = nil;
    NSDictionary *reply = [self post:@"https://accounts.spotify.com/api/token" values:@{@"client_id":S6ClientId, @"grant_type":@"urn:ietf:params:oauth:grant-type:device_code", @"device_code":self.deviceCode ?: @""} status:&status error:&error];
    if (self.generation != generation) return;
    NSString *token = S6Str(reply[@"access_token"]);
    if (status == 200 && token.length && S6Str(reply[@"token_type"]).length && [S6Str(reply[@"token_type"]) caseInsensitiveCompare:@"Bearer"] == NSOrderedSame) {
        self.deviceCode = nil;self.state = S6DeviceAuthConnecting;[self changed:generation];
        // Spotify's AP derives the username from the token and returns reusable
        // credentials. The existing account is replaced only after APWelcome.
        S6Main(^{
            if (self.generation != generation) return;
            [[S6Session shared] loginWithAccessToken:token completion:^(NSError *failure) {
                if(self.generation != generation) return;
                if(failure) { [self fail:failure.localizedDescription generation:generation];return; }
                self.state=S6DeviceAuthComplete;[self changed:generation];
                [[NSNotificationCenter defaultCenter] postNotificationName:S6LibraryDidChangeNotification object:nil];
            }];
        });
        return;
    }
    NSString *reason = S6Str(reply[@"error"]);
    if ([reason isEqualToString:@"authorization_pending"]) { [self schedulePoll:generation];return; }
    if ([reason isEqualToString:@"slow_down"]) { self.interval += 5;[self schedulePoll:generation];return; }
    if (!reply || status >= 500 || status == 429) {
        self.interval = MAX(self.interval, 10);[self schedulePoll:generation];return;
    }
    NSString *message = [reason isEqualToString:@"access_denied"] ? L(@"You declined the login on Spotify. You can request another code.") :
        [reason isEqualToString:@"expired_token"] ? L(@"This login code has expired. Request a new code.") : L(@"Spotify refused the login code. Request a new one or use Spotify Connect.");
    [self fail:message generation:generation];
}

+ (NSDictionary *)protocolSelfTest
{
    S6DeviceAuthProbe *(^probe)(NSString *) = ^S6DeviceAuthProbe *(NSString *reason) {
        S6DeviceAuthProbe *p=[[S6DeviceAuthProbe alloc] init];p.state=S6DeviceAuthWaiting;
        p.expiresAt=[NSDate dateWithTimeIntervalSinceNow:60];p.deviceCode=@"test-only";p.interval=5;
        p.reply=@{@"error":reason};p.replyStatus=400;return p;
    };
    S6DeviceAuthProbe *pending=probe(@"authorization_pending");[pending poll:0];
    S6DeviceAuthProbe *slow=probe(@"slow_down");[slow poll:0];
    S6DeviceAuthProbe *denied=probe(@"access_denied");[denied poll:0];
    S6DeviceAuthProbe *expired=probe(@"authorization_pending");expired.expiresAt=[NSDate dateWithTimeIntervalSinceNow:-1];[expired poll:0];
    S6DeviceAuthProbe *cancelled=probe(@"authorization_pending");[cancelled cancel];[cancelled poll:0];
    return @{@"pending":@(pending.state==S6DeviceAuthWaiting && pending.scheduled==1),
             @"slowDown":@(slow.interval==10 && slow.scheduled==1),
             @"denied":@(denied.state==S6DeviceAuthFailed && denied.scheduled==0),
             @"expired":@(expired.state==S6DeviceAuthFailed && expired.requests==0),
             @"cancelled":@(cancelled.requests==0 && cancelled.state==S6DeviceAuthIdle)};
}
@end

@implementation S6DeviceAuthProbe
- (NSDictionary *)post:(NSString *)url values:(NSDictionary *)values status:(NSInteger *)status error:(NSError **)error
{
    self.requests++;if(status) *status=self.replyStatus;return self.reply;
}
- (void)schedulePoll:(NSUInteger)generation { self.scheduled++; }
@end
