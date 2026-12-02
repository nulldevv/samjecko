#import <Foundation/Foundation.h>
#import "TRTorrent.h"

@interface TRTorrentManager : NSObject

+ (instancetype)sharedManager;

@property (nonatomic, strong, readonly) NSArray *torrents;
@property (nonatomic, assign, readonly) double totalDownloadSpeed;
@property (nonatomic, assign, readonly) double totalUploadSpeed;

- (void)start;
- (void)stop;

- (TRTorrent *)addTorrentWithData:(NSData *)data savePath:(NSString *)path error:(NSError **)error;
- (TRTorrent *)addTorrentWithMagnetURI:(NSString *)uri savePath:(NSString *)path error:(NSError **)error;

- (void)startTorrent:(TRTorrent *)torrent;
- (void)pauseTorrent:(TRTorrent *)torrent;
- (void)removeTorrent:(TRTorrent *)torrent deleteFiles:(BOOL)deleteFiles;

- (void)startTorrentWithHash:(NSString *)hashHex;
- (void)pauseTorrentWithHash:(NSString *)hashHex;

- (TRTorrent *)torrentForHashHex:(NSString *)hashHex;

- (void)saveState;
- (void)loadState;

@end
