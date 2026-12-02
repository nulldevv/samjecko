// WPClient.m - Central MusicBee Remote client and protocol controller.
#import "WPClient.h"
#import "WPBsdSocket.h"
#import "WPCommon.h"
#include <string.h>
#import <AudioToolbox/AudioToolbox.h>

static NSData *WPDecodeBase64(NSString *string)
{
    if (!string.length) return nil;
    NSString *clean = string;
    NSRange marker = [clean rangeOfString:@"base64," options:NSCaseInsensitiveSearch];
    if (marker.location != NSNotFound) {
        clean = [clean substringFromIndex:marker.location + marker.length];
    }
    static int8_t decodeTable[256];
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        memset(decodeTable, -1, sizeof(decodeTable));
        for (int i = 'A'; i <= 'Z'; i++) decodeTable[i] = (int8_t)(i - 'A');
        for (int i = 'a'; i <= 'z'; i++) decodeTable[i] = (int8_t)(i - 'a' + 26);
        for (int i = '0'; i <= '9'; i++) decodeTable[i] = (int8_t)(i - '0' + 52);
        decodeTable[(uint8_t)'+'] = 62;
        decodeTable[(uint8_t)'/'] = 63;
    });

    const char *chars = [clean UTF8String];
    if (!chars) return nil;
    size_t len = strlen(chars);
    NSMutableData *data = [NSMutableData dataWithCapacity:(len * 3) / 4];
    uint32_t buffer = 0;
    int bits = 0;
    for (size_t i = 0; i < len; i++) {
        uint8_t c = (uint8_t)chars[i];
        if (c == '=') break;
        int8_t val = decodeTable[c];
        if (val == -1) continue;
        buffer = (buffer << 6) | (uint32_t)val;
        bits += 6;
        if (bits >= 8) {
            bits -= 8;
            uint8_t byte = (uint8_t)((buffer >> bits) & 0xFF);
            [data appendBytes:&byte length:1];
        }
    }
    return data.length ? data : nil;
}


static NSString * const kPrefHost = @"WPPreferredHost";
static NSString * const kPrefPort = @"WPPreferredPort";
static NSString * const kPrefVibrate = @"WPVibrateOnTrackChange";
static NSString * const kPrefScreen = @"WPKeepScreenAwake";

@interface WPClient () <WPBsdSocketDelegate> {
    WPBsdSocket *_socket;
    NSTimer *_pollTimer;
    NSString *_lastTrackSignature;
}

@property (nonatomic, readwrite) WPConnectionState connectionState;
@property (nonatomic, readwrite) WPTrack *currentTrack;
@property (nonatomic, readwrite) WPPlayerStatus *playerStatus;
@property (nonatomic, readwrite) WPLyrics *currentLyrics;
@property (nonatomic, readwrite) NSArray *playlists;
@property (nonatomic, readwrite) WPServerInfo *currentServer;
@property (nonatomic, readwrite) NSError *lastError;

@end

@implementation WPClient

+ (instancetype)sharedClient
{
    static WPClient *sShared = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        sShared = [[WPClient alloc] init];
    });
    return sShared;
}

- (instancetype)init
{
    self = [super init];
    if (self) {
        _socket = [[WPBsdSocket alloc] init];
        _socket.delegate = self;
        _playerStatus = [[WPPlayerStatus alloc] init];
        _queueItems = @[];
        _playlists = @[];

        NSUserDefaults *defs = [NSUserDefaults standardUserDefaults];
        _vibrateOnTrackChange = [defs objectForKey:kPrefVibrate] ? [defs boolForKey:kPrefVibrate] : YES;
        _keepScreenAwake = [defs boolForKey:kPrefScreen];

        [self applyScreenAwakePreference];
    }
    return self;
}

- (void)setVibrateOnTrackChange:(BOOL)vibrateOnTrackChange
{
    _vibrateOnTrackChange = vibrateOnTrackChange;
    [[NSUserDefaults standardUserDefaults] setBool:vibrateOnTrackChange forKey:kPrefVibrate];
    [[NSUserDefaults standardUserDefaults] synchronize];
}

- (void)setKeepScreenAwake:(BOOL)keepScreenAwake
{
    _keepScreenAwake = keepScreenAwake;
    [[NSUserDefaults standardUserDefaults] setBool:keepScreenAwake forKey:kPrefScreen];
    [[NSUserDefaults standardUserDefaults] synchronize];
    [self applyScreenAwakePreference];
}

- (void)applyScreenAwakePreference
{
    [UIApplication sharedApplication].idleTimerDisabled = self.keepScreenAwake;
}

#pragma mark - Connection Management

- (void)connectToServer:(WPServerInfo *)server
{
    if (!server) return;
    self.currentServer = server;
    [self connectToHost:server.host port:server.port];
}

- (void)connectToHost:(NSString *)host port:(NSInteger)port
{
    [self disconnect];

    if (!host || [host length] == 0) return;
    if (port <= 0) port = 3000;

    self.currentServer = [WPServerInfo serverWithName:host host:host port:port];

    [[NSUserDefaults standardUserDefaults] setObject:host forKey:kPrefHost];
    [[NSUserDefaults standardUserDefaults] setInteger:port forKey:kPrefPort];
    [[NSUserDefaults standardUserDefaults] synchronize];

    self.connectionState = WPConnectionStateConnecting;
    self.lastError = nil;
    [[NSNotificationCenter defaultCenter] postNotificationName:WPConnectionStateDidChangeNotification object:self];

    WPLog(@"Connecting to %@:%ld...", host, (long)port);
    [_socket connectToHost:host port:port timeout:8.0];
}

- (void)disconnect
{
    [_pollTimer invalidate];
    _pollTimer = nil;

    [_socket disconnect];
    self.connectionState = WPConnectionStateDisconnected;
    [[NSNotificationCenter defaultCenter] postNotificationName:WPConnectionStateDidChangeNotification object:self];
}

- (void)reconnect
{
    NSString *host = [[NSUserDefaults standardUserDefaults] stringForKey:kPrefHost];
    NSInteger port = [[NSUserDefaults standardUserDefaults] integerForKey:kPrefPort];
    if (host && [host length] > 0) {
        [self connectToHost:host port:port > 0 ? port : 3000];
    }
}

#pragma mark - WPBsdSocketDelegate

- (void)socketDidConnect:(WPBsdSocket *)sock
{
    self.connectionState = WPConnectionStateHandshaking;
    [[NSNotificationCenter defaultCenter] postNotificationName:WPConnectionStateDidChangeNotification object:self];

    WPLog(@"Socket open. Sending platform and protocol handshake...");
    // 1. Identify platform as iOS
    [self sendContext:@"player" data:@"iOS"];

    // 2. Protocol handshake V4
    NSDictionary *protoData = @{
        @"protocol_version": @4,
        @"no_broadcast": @NO,
        @"client_id": @"Wasp"
    };
    [self sendContext:@"protocol" data:protoData];
}

- (void)socket:(WPBsdSocket *)sock didReceiveLine:(NSString *)line
{
    NSData *lineData = [line dataUsingEncoding:NSUTF8StringEncoding];
    if (!lineData) return;

    NSError *jsonError = nil;
    id obj = [NSJSONSerialization JSONObjectWithData:lineData options:0 error:&jsonError];
    if (jsonError || ![obj isKindOfClass:[NSDictionary class]]) {
        return;
    }

    NSDictionary *msg = (NSDictionary *)obj;
    NSString *context = msg[@"context"];
    id data = msg[@"data"];

    if (![context isKindOfClass:[NSString class]]) return;
    [self handleMessageWithContext:context data:data];
}

- (void)socket:(WPBsdSocket *)sock didDisconnectWithError:(NSError *)error
{
    WPLog(@"Socket disconnected: %@", error ? [error localizedDescription] : @"Clean disconnect");
    [_pollTimer invalidate];
    _pollTimer = nil;

    self.connectionState = WPConnectionStateDisconnected;
    self.lastError = error;
    [[NSNotificationCenter defaultCenter] postNotificationName:WPConnectionStateDidChangeNotification object:self];
}

#pragma mark - Protocol Dispatch

- (void)handleMessageWithContext:(NSString *)context data:(id)data
{
    if ([context isEqualToString:@"protocol"]) {
        WPLog(@"Handshake confirmed by server. Protocol data: %@", data);
        self.connectionState = WPConnectionStateConnected;
        [[NSNotificationCenter defaultCenter] postNotificationName:WPConnectionStateDidChangeNotification object:self];

        // Trigger initial state bundle
        [self sendContext:@"init" data:[NSNull null]];
        [self requestQueue];
        [self requestPlaylists];

        // Start 1-second position polling timer for smooth scrubber
        [_pollTimer invalidate];
        _pollTimer = [NSTimer scheduledTimerWithTimeInterval:1.0
                                                      target:self
                                                    selector:@selector(handlePositionTick:)
                                                    userInfo:nil
                                                     repeats:YES];
        return;
    }

    if ([context isEqualToString:@"ping"]) {
        [self sendContext:@"pong" data:[NSNull null]];
        return;
    }

    if ([context isEqualToString:@"playerstatus"]) {
        if ([data isKindOfClass:[NSDictionary class]]) {
            [self.playerStatus updateFromDictionary:data];
            [[NSNotificationCenter defaultCenter] postNotificationName:WPPlayerStatusDidChangeNotification object:self];
        }
        return;
    }

    if ([context isEqualToString:@"nowplayingtrack"]) {
        if ([data isKindOfClass:[NSDictionary class]]) {
            WPTrack *newTrack = [WPTrack trackFromDictionary:data];
            NSString *sig = [NSString stringWithFormat:@"%@ - %@", newTrack.artist, newTrack.title];
            BOOL isNewTrack = ![_lastTrackSignature isEqualToString:sig];

            if (isNewTrack && self.currentTrack) {
                _lastTrackSignature = sig;
                if (self.vibrateOnTrackChange) {
                    AudioServicesPlaySystemSound(kSystemSoundID_Vibrate);
                }
            } else {
                _lastTrackSignature = sig;
            }

            self.currentTrack = newTrack;
            [[NSNotificationCenter defaultCenter] postNotificationName:WPTrackDidChangeNotification object:self];

            // Request cover art and lyrics if not already supplied
            [self sendContext:@"nowplayingcover" data:[NSNull null]];
            [self sendContext:@"nowplayinglyrics" data:[NSNull null]];
        }
        return;
    }

    if ([context isEqualToString:@"nowplayingposition"]) {
        if ([data isKindOfClass:[NSDictionary class]]) {
            [self.playerStatus updatePositionFromDictionary:data];
            [[NSNotificationCenter defaultCenter] postNotificationName:WPPlayerStatusDidChangeNotification object:self];
        }
        return;
    }

    if ([context isEqualToString:@"nowplayingcover"]) {
        if ([data isKindOfClass:[NSDictionary class]]) {
            NSInteger status = ([data[@"status"] respondsToSelector:@selector(integerValue)] ? [data[@"status"] integerValue] : 0);
            NSString *b64 = data[@"cover"];
            if (status == 200 && [b64 isKindOfClass:[NSString class]] && b64.length > 0) {
                NSData *imgData = WPDecodeBase64(b64);
                if (imgData) {
                    UIImage *img = [UIImage imageWithData:imgData];
                    if (img && self.currentTrack) {
                        self.currentTrack.coverImage = img;
                        [[NSNotificationCenter defaultCenter] postNotificationName:WPCoverArtDidChangeNotification object:self];
                    }
                }
            }
        }
        return;
    }

    if ([context isEqualToString:@"nowplayinglyrics"]) {
        if ([data isKindOfClass:[NSDictionary class]]) {
            NSString *rawLyrics = data[@"lyrics"];
            if ([rawLyrics isKindOfClass:[NSString class]] && rawLyrics.length > 0) {
                self.currentLyrics = [WPLyrics lyricsFromString:rawLyrics];
                [[NSNotificationCenter defaultCenter] postNotificationName:WPLyricsDidChangeNotification object:self];
            }
        }
        return;
    }

    if ([context isEqualToString:@"nowplayingrating"]) {
        if (self.currentTrack) {
            if ([data respondsToSelector:@selector(integerValue)]) self.currentTrack.rating = [data integerValue];
            [[NSNotificationCenter defaultCenter] postNotificationName:WPTrackDidChangeNotification object:self];
        }
        return;
    }

    if ([context isEqualToString:@"nowplayinglist"]) {
        if ([data isKindOfClass:[NSArray class]]) {
            NSMutableArray *items = [NSMutableArray array];
            NSInteger idx = 0;
            for (NSDictionary *dict in (NSArray *)data) {
                WPQueueItem *item = [WPQueueItem itemFromDictionary:dict defaultIndex:idx++];
                if (item) [items addObject:item];
            }
            self.queueItems = [items copy];
            [[NSNotificationCenter defaultCenter] postNotificationName:WPQueueDidChangeNotification object:self];
        }
        return;
    }

    if ([context isEqualToString:@"nowplayinglistchanged"]) {
        [self requestQueue];
        return;
    }

    if ([context isEqualToString:@"playlistlist"] || [context isEqualToString:@"playlists"]) {
        if ([data isKindOfClass:[NSArray class]]) {
            NSMutableArray *list = [NSMutableArray array];
            for (NSDictionary *dict in (NSArray *)data) {
                WPPlaylist *pl = [WPPlaylist playlistFromDictionary:dict];
                if (pl) [list addObject:pl];
            }
            self.playlists = [list copy];
            [[NSNotificationCenter defaultCenter] postNotificationName:WPPlaylistsDidChangeNotification object:self];
        }
        return;
    }
}

- (void)handlePositionTick:(NSTimer *)timer
{
    if (self.connectionState == WPConnectionStateConnected && self.playerStatus.state == WPPlayStatePlaying) {
        [self sendContext:@"nowplayingposition" data:[NSNull null]];
    }
}

#pragma mark - Sending Commands

- (void)sendContext:(NSString *)context data:(id)data
{
    if (![context isKindOfClass:[NSString class]]) return;
    NSDictionary *payload = @{
        @"context": context,
        @"data": data ?: [NSNull null]
    };

    NSError *err = nil;
    NSData *jsonData = [NSJSONSerialization dataWithJSONObject:payload options:0 error:&err];
    if (err || !jsonData) {
        WPLog(@"Failed to serialize command %@: %@", context, err);
        return;
    }

    NSString *jsonStr = [[NSString alloc] initWithData:jsonData encoding:NSUTF8StringEncoding];
    [_socket sendLine:jsonStr];
}

#pragma mark - Playback Controls

- (void)playPause
{
    [self sendContext:@"playerplaypause" data:[NSNull null]];
}

- (void)play
{
    [self sendContext:@"playerplay" data:[NSNull null]];
}

- (void)pause
{
    [self sendContext:@"playerpause" data:[NSNull null]];
}

- (void)stop
{
    [self sendContext:@"playerstop" data:[NSNull null]];
}

- (void)next
{
    [self sendContext:@"playernext" data:[NSNull null]];
}

- (void)previous
{
    [self sendContext:@"playerprevious" data:[NSNull null]];
}

- (void)setVolume:(NSInteger)volume
{
    if (volume < 0) volume = 0;
    if (volume > 100) volume = 100;
    self.playerStatus.volume = volume;
    [self sendContext:@"playervolume" data:@(volume)];
}

- (void)seekToPosition:(NSInteger)positionMs
{
    if (positionMs < 0) positionMs = 0;
    self.playerStatus.positionMs = positionMs;
    [self sendContext:@"nowplayingposition" data:@(positionMs)];
}

- (void)setRating:(NSInteger)stars
{
    if (stars < 0) stars = 0;
    if (stars > 5) stars = 5;
    if (self.currentTrack) {
        self.currentTrack.rating = stars;
    }
    [self sendContext:@"nowplayingrating" data:[NSString stringWithFormat:@"%ld", (long)stars]];
}

- (void)toggleShuffle
{
    [self sendContext:@"playershuffle" data:[NSNull null]];
}

- (void)cycleRepeat
{
    [self sendContext:@"playerrepeat" data:[NSNull null]];
}

- (void)requestQueue
{
    [self sendContext:@"nowplayinglist" data:@{ @"offset": @0, @"limit": @150 }];
}

- (void)playQueueIndex:(NSInteger)index
{
    [self sendContext:@"nowplayinglistplay" data:@(index)];
}

- (void)removeQueueIndex:(NSInteger)index
{
    [self sendContext:@"nowplayinglistremove" data:@(index)];
}

- (void)requestPlaylists
{
    [self sendContext:@"playlists" data:[NSNull null]];
}

- (void)playPlaylistNamed:(NSString *)name
{
    if (!name) return;
    [self sendContext:@"playlistplay" data:name];
}

@end
