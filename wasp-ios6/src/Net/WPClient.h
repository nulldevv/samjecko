// WPClient.h - Central MusicBee Remote client and protocol controller.
#import <Foundation/Foundation.h>
#import "WPTrack.h"
#import "WPPlayerStatus.h"
#import "WPQueueItem.h"
#import "WPPlaylist.h"
#import "WPLyrics.h"
#import "WPServerInfo.h"

typedef NS_ENUM(NSInteger, WPConnectionState) {
    WPConnectionStateDisconnected = 0,
    WPConnectionStateConnecting,
    WPConnectionStateHandshaking,
    WPConnectionStateConnected,
};

@interface WPClient : NSObject

+ (instancetype)sharedClient;

// State
@property (nonatomic, readonly) WPConnectionState connectionState;
@property (nonatomic, readonly) WPTrack *currentTrack;
@property (nonatomic, readonly) WPPlayerStatus *playerStatus;
@property (nonatomic, readonly) WPLyrics *currentLyrics;
@property (nonatomic, strong) NSArray *queueItems; // Array of WPQueueItem
@property (nonatomic, readonly) NSArray *playlists;  // Array of WPPlaylist
@property (nonatomic, readonly) WPServerInfo *currentServer;
@property (nonatomic, readonly) NSError *lastError;

// Preferences
@property (nonatomic, assign) BOOL vibrateOnTrackChange;
@property (nonatomic, assign) BOOL keepScreenAwake;

// Connection
- (void)connectToServer:(WPServerInfo *)server;
- (void)connectToHost:(NSString *)host port:(NSInteger)port;
- (void)disconnect;
- (void)reconnect;

// Playback Control Commands
- (void)playPause;
- (void)play;
- (void)pause;
- (void)stop;
- (void)next;
- (void)previous;
- (void)setVolume:(NSInteger)volume; // 0..100
- (void)seekToPosition:(NSInteger)positionMs;
- (void)setRating:(NSInteger)stars; // 0..5
- (void)toggleShuffle;
- (void)cycleRepeat;

// Queue & Playlists
- (void)requestQueue;
- (void)playQueueIndex:(NSInteger)index;
- (void)removeQueueIndex:(NSInteger)index;
- (void)requestPlaylists;
- (void)playPlaylistNamed:(NSString *)name;

@end
