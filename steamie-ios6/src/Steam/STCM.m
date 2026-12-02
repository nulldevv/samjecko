#import "STCM.h"
#import "STNWebSocket.h"
#import "STProtocol.h"
#import "STServices.h"
#import <poll.h>
#import <zlib.h>

@interface STCMJob : NSObject
@property(nonatomic, strong) STNHTTPTask *task;
@property(nonatomic, copy) STResult completion;
@property(nonatomic, copy) NSString *method;
@property(nonatomic, strong) NSDictionary *fields;
@property(nonatomic, copy) NSString *identifier;
@property(nonatomic) double deadline;
@property(nonatomic) BOOL sent;
@property(nonatomic, copy) NSString *account;
@end
@implementation STCMJob
@end

@interface STCM ()
@property(nonatomic, strong) NSLock *lock;
@property(nonatomic, strong) NSMutableArray *jobs;
@property(nonatomic) BOOL preparing;
@property(nonatomic) BOOL running;
@property(nonatomic) NSUInteger serial;
@property(nonatomic, copy) NSString *account;
@end
@implementation STCM
+ (instancetype)shared
{
    static STCM *cm;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        cm = [STCM new];
        cm.lock = [NSLock new];
        cm.jobs = [NSMutableArray array];
    });
    return cm;
}
+ (STNHTTPTask *)call:(NSString *)method fields:(NSDictionary *)fields completion:(STResult)c
{
    STCM *cm = [self shared];
    STCMJob *job = [STCMJob new];
    job.task = [STNHTTPTask new];
    job.completion = c;
    job.method = method;
    job.fields = fields;
    job.account = STSID();
    job.identifier = [NSString stringWithFormat:@"%lu", (unsigned long)++cm.serial];
    job.deadline = [NSDate timeIntervalSinceReferenceDate] + 60;
    [cm.lock lock];
    [cm.jobs addObject:job];
    [cm.lock unlock];
    if (!cm.running && !cm.preparing)
        [cm prepare];
    return job.task;
}
- (NSArray *)snapshot
{
    [self.lock lock];
    NSArray *a = [self.jobs copy];
    [self.lock unlock];
    return a;
}
- (void)finish:(STCMJob *)job value:(id)value error:(NSError *)e
{
    [self.lock lock];
    BOOL present = [self.jobs containsObject:job];
    [self.jobs removeObject:job];
    [self.lock unlock];
    if (!present)
        return;
    NSString *account = self.account;
    dispatch_async(dispatch_get_main_queue(), ^{
        if (job.task.isCancelled)
            return;
        if (![account isEqualToString:STSID()])
            job.completion(nil, ALMakeError(-25, STText(@"Account changed. Reopen chat.",
                                                        @"Účet se změnil. Otevři chat znovu.")));
        else
            job.completion(value, e);
    });
}
- (void)fail:(NSError *)error
{
    for (STCMJob *job in [self snapshot])
        [self finish:job value:nil error:error];
}
- (void)prepare
{
    self.preparing = YES;
    self.account = STSID();
    NSString *sid = self.account;
    [STAccounts token:^(id access, NSError *e) {
        if (e)
        {
            self.preparing = NO;
            [self fail:e];
            return;
        }
        NSString *cookie = [NSString
            stringWithFormat:@"steamLoginSecure=%@",
                             [ALUtils urlEncode:[NSString stringWithFormat:@"%@||%@", sid, access]]];
        [STNHTTP
               getJSON:@"https://steamcommunity.com/chat/clientjstoken"
               headers:@{@"Cookie" : cookie}
            completion:^(id raw, NSInteger status, NSError *error) {
                NSDictionary *login = STNDict(raw);
                if (error || ![login[@"logged_in"] boolValue] || ![login[@"token"] length] ||
                    ![sid isEqual:login[@"steamid"]] || ![sid isEqual:STSID()])
                {
                    self.preparing = NO;
                    [self
                        fail:error
                                 ?: ALMakeError(
                                        -21, STText(@"Steam could not authorize chat. Try signing in again.",
                                                    @"Steam nepovolil přihlášení do chatu. Zkus se přihlásit "
                                                    @"znovu."))];
                    return;
                }
                [STNHTTP getJSON:@"https://api.steampowered.com/ISteamDirectory/GetCMListForConnect/v1/"
                                 @"?cmtype=websockets&cellid=0"
                         headers:nil
                      completion:^(id list, NSInteger code, NSError *err) {
                          NSArray *servers = STNArr(STNDict(STNDict(list)[@"response"])[@"serverlist"]);
                          NSMutableArray *urls = [NSMutableArray array];
                          for (NSDictionary *s in servers)
                          {
                              NSString *endpoint = STNStr(s[@"endpoint"]);
                              NSURL *url = [NSURL
                                  URLWithString:[NSString stringWithFormat:@"wss://%@/cmsocket/", endpoint]];
                              if ([url.host hasSuffix:@".steamserver.net"] && !url.user && !url.password &&
                                  urls.count < 3)
                                  [urls addObject:url];
                          }
                          self.preparing = NO;
                          if (err || !urls.count)
                          {
                              [self fail:err
                                             ?: ALMakeError(-26,
                                                            STText(@"Steam chat servers are unavailable.",
                                                                   @"Servery Steam chatu nejsou dostupné."))];
                              return;
                          }
                          self.running = YES;
                          dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
                              @autoreleasepool
                              {
                                  [self run:urls login:login];
                              }
                          });
                      }];
            }];
    }];
}
- (BOOL)send:(uint32_t)type
      fields:(NSDictionary *)fields
        body:(NSData *)body
      socket:(STNWebSocket *)socket
       error:(NSError **)e
{
    NSData *header = STProtoEncode(@"CMsgProtoBufHeader", fields);
    if (!header || !body)
    {
        if (e)
            *e = ALMakeError(-26, @"Invalid Steam protocol layout.");
        return NO;
    }
    uint32_t words[2] = {CFSwapInt32HostToLittle(type | 0x80000000),
                         CFSwapInt32HostToLittle((uint32_t)header.length)};
    NSMutableData *packet = [NSMutableData dataWithBytes:words length:8];
    [packet appendData:header];
    [packet appendData:body];
    return [socket sendData:packet error:e];
}
- (BOOL)unpack:(NSData *)packet depth:(NSUInteger)depth output:(NSMutableArray *)output
{
    if (packet.length < 8 || depth > 4 || output.count > 500)
        return NO;
    uint32_t words[2];
    memcpy(words, packet.bytes, 8);
    uint32_t type = CFSwapInt32LittleToHost(words[0]), size = CFSwapInt32LittleToHost(words[1]);
    if (!(type & 0x80000000) || size > packet.length - 8)
        return NO;
    type &= 0x7fffffff;
    NSDictionary *h = STProtoDecode(@"CMsgProtoBufHeader", [packet subdataWithRange:NSMakeRange(8, size)]);
    NSData *body = [packet subdataWithRange:NSMakeRange(8 + size, packet.length - 8 - size)];
    if (type == 1)
    {
        NSDictionary *multi = STProtoDecode(@"CMsgMulti", body);
        NSData *payload = multi[@"message_body"];
        NSUInteger uncompressed = [multi[@"size_unzipped"] unsignedIntegerValue];
        if (uncompressed)
        {
            if (uncompressed > 8 * 1024 * 1024)
                return NO;
            NSMutableData *inflated = [NSMutableData dataWithLength:uncompressed];
            z_stream stream = {0};
            stream.next_in = (Bytef *)payload.bytes;
            stream.avail_in = (uInt)payload.length;
            stream.next_out = inflated.mutableBytes;
            stream.avail_out = (uInt)uncompressed;
            if (inflateInit2(&stream, 15 + 32) != Z_OK)
                return NO;
            int result = inflate(&stream, Z_FINISH);
            inflateEnd(&stream);
            if (result != Z_STREAM_END || stream.total_out != uncompressed)
                return NO;
            payload = inflated;
        }
        NSUInteger offset = 0;
        while (offset < payload.length)
        {
            if (payload.length - offset < 4)
                return NO;
            uint32_t n;
            memcpy(&n, (const uint8_t *)payload.bytes + offset, 4);
            n = CFSwapInt32LittleToHost(n);
            offset += 4;
            if (n > payload.length - offset || ![self unpack:[payload subdataWithRange:NSMakeRange(offset, n)]
                                                       depth:depth + 1
                                                      output:output])
                return NO;
            offset += n;
        }
    }
    else if (h)
        [output addObject:@{@"type" : @(type), @"header" : h, @"body" : body}];
    return YES;
}
- (void)run:(NSArray *)urls login:(NSDictionary *)login
{
    STNWebSocket *socket = nil;
    NSError *error = nil;
    // Connection attempts may retry; an application message is never replayed.
    for (NSURL *url in urls)
    {
        error = nil;
        socket = [STNWebSocket new];
        if ([socket connectToURL:url
                          origin:@"https://steamcommunity.com"
                       userAgent:@"Steamie/0.2"
                          verify:YES
                           error:&error])
            break;
        [socket close];
        socket = nil;
    }
    BOOL loggedIn = NO;
    double began = [NSDate timeIntervalSinceReferenceDate], heartbeat = began, idle = began;
    NSInteger interval = 15;
    NSMutableDictionary *header = [@{@"steamid" : self.account, @"client_sessionid" : @0} mutableCopy];
    if (socket)
    {
        [socket.socket setReadTimeoutMs:1000];
        [self send:9805
            fields:@{}
              body:STProtoEncode(@"CMsgClientHello", @{@"protocol_version" : @65580})
            socket:socket
             error:&error];
        if (!error)
            [self send:5514
                fields:header
                  body:STProtoEncode(@"CMsgClientLogon", @{
                      @"protocol_version" : @65580,
                      @"client_os_type" : @4294966596ULL,
                      @"ui_mode" : @4,
                      @"chat_mode" : @2,
                      @"account_name" : login[@"account_name"] ?: @"",
                      @"web_logon_nonce" : login[@"token"]
                  })
                socket:socket
                 error:&error];
    }
    while (socket && !error)
    {
        @autoreleasepool
        {
            double now = [NSDate timeIntervalSinceReferenceDate];
            for (STCMJob *job in [self snapshot])
            {
                if (job.task.isCancelled)
                {
                    [self finish:job value:nil error:nil];
                    continue;
                }
                if (![job.account isEqual:self.account])
                {
                    [self finish:job value:nil error:ALMakeError(-25, @"Account changed. Reopen chat.")];
                    continue;
                }
                if (now > job.deadline)
                {
                    [self
                        finish:job
                         value:nil
                         error:ALMakeError(-4, STText(@"Steam chat request timed out. Refresh to retry.",
                                                      @"Požadavek na chat vypršel. Zkus obnovit stránku."))];
                    continue;
                }
                idle = now;
                if (loggedIn && !job.sent)
                {
                    job.sent = YES;
                    job.deadline = now + 20;
                    NSMutableDictionary *h = [header mutableCopy];
                    h[@"jobid_source"] = job.identifier;
                    h[@"target_job_name"] = [NSString stringWithFormat:@"ChatRoom.%@#1", job.method];
                    NSData *body = STProtoEncode(
                        [NSString stringWithFormat:@"CChatRoom_%@_Request", job.method], job.fields);
                    if (![self send:151 fields:h body:body socket:socket error:&error])
                        break;
                }
            }
            if (error)
                break;
            if (now - idle > 45)
                break;
            if (!loggedIn && now - began > 25)
            {
                error = ALMakeError(-4, @"Steam chat sign-in timed out.");
                break;
            }
            if (loggedIn && now - heartbeat >= interval)
            {
                heartbeat = now;
                [self send:703
                    fields:header
                      body:STProtoEncode(@"CMsgClientHeartBeat", @{@"send_reply" : @YES})
                    socket:socket
                     error:&error];
                if (error)
                    break;
            }
            struct pollfd fd = {socket.socket.fileDescriptor, POLLIN, 0};
            if (![socket.socket hasBufferedData] && poll(&fd, 1, 150) <= 0)
                continue;
            BOOL closed = NO;
            NSArray *messages = [socket readMessages:&closed error:&error];
            for (NSData *data in messages)
            {
                NSMutableArray *packets = [NSMutableArray array];
                if (![self unpack:data depth:0 output:packets])
                {
                    error = ALMakeError(-26, @"Invalid Steam chat packet.");
                    break;
                }
                for (NSDictionary *packet in packets)
                {
                    NSInteger type = [packet[@"type"] integerValue];
                    NSDictionary *h = packet[@"header"];
                    if (type == 751)
                    {
                        NSDictionary *r = STProtoDecode(@"CMsgClientLogonResponse", packet[@"body"]);
                        NSInteger status = [r[@"eresult"] integerValue];
                        if (status != 1)
                        {
                            error = ALMakeError(
                                status,
                                [NSString stringWithFormat:STText(@"Steam could not connect chat (%ld).",
                                                                  @"Steam nemohl připojit chat (%ld)."),
                                                           (long)status]);
                            break;
                        }
                        loggedIn = YES;
                        header[@"client_sessionid"] = h[@"client_sessionid"] ?: @0;
                        interval = MAX(5, [r[@"heartbeat_seconds"] integerValue] ?: 15);
                    }
                    else if (type == 147)
                    {
                        NSString *identifier = STNStr(h[@"jobid_target"]);
                        for (STCMJob *job in [self snapshot])
                            if ([job.identifier isEqual:identifier])
                            {
                                NSInteger status = [h[@"eresult"] integerValue];
                                NSDictionary *r = STProtoDecode(
                                    [NSString stringWithFormat:@"CChatRoom_%@_Response", job.method],
                                    packet[@"body"]);
                                NSError *err =
                                    status != 1
                                        ? ALMakeError(
                                              status,
                                              [NSString stringWithFormat:STText(@"Steam rejected %@ (%ld).",
                                                                                @"Steam odmítl %@ (%ld)."),
                                                                         job.method, (long)status])
                                    : !r ? ALMakeError(-26, @"Unreadable Steam chat response.")
                                         : nil;
                                [self finish:job value:r error:err];
                                break;
                            }
                    }
                    else if (type == 757)
                    {
                        error = ALMakeError(-21, STText(@"Steam disconnected chat. Refresh to reconnect.",
                                                        @"Steam odpojil chat. Obnov stránku pro připojení."));
                        break;
                    }
                }
                if (error)
                    break;
            }
            if (closed && !error)
                error = ALMakeError(
                    -9, STText(@"Steam chat connection closed.", @"Spojení se Steam chatem se uzavřelo."));
        }
    }
    [socket close];
    [self fail:error ?: ALMakeError(-9, @"Steam chat connection closed.")];
    dispatch_async(dispatch_get_main_queue(), ^{
        self.running = NO;
        if ([self snapshot].count)
            [self prepare];
    });
}
@end
