#import <Foundation/Foundation.h>
#import "TRTorrent.h"
#import "TRTrackerItem.h"

@interface TRTrackerClient : NSObject

@property (nonatomic, copy) NSString *peerId;
@property (nonatomic, assign) NSInteger port;

+ (instancetype)sharedClient;

// Announces torrent to a specific tracker
- (void)announceTorrent:(TRTorrent *)torrent tracker:(TRTrackerItem *)tracker event:(NSString *)event completion:(void (^)(NSArray *peers, NSError *error))completion;

// Announces torrent to all its trackers
- (void)announceTorrentToAllTrackers:(TRTorrent *)torrent event:(NSString *)event completion:(void (^)(NSArray *discoveredPeers))completion;

@end
