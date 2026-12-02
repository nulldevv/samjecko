#import <Foundation/Foundation.h>
#import "TRFileItem.h"
#import "TRPeerItem.h"
#import "TRTrackerItem.h"

typedef NS_ENUM(NSInteger, TRTorrentState) {
    TRTorrentStateQueued = 0,
    TRTorrentStateChecking = 1,
    TRTorrentStateDownloading = 2,
    TRTorrentStateSeeding = 3,
    TRTorrentStatePaused = 4,
    TRTorrentStateCompleted = 5,
    TRTorrentStateError = 6
};

@interface TRTorrent : NSObject

@property (nonatomic, copy) NSString *name;
@property (nonatomic, copy) NSString *comment;
@property (nonatomic, copy) NSString *createdBy;
@property (nonatomic, strong) NSDate *creationDate;
@property (nonatomic, strong) NSData *infoHash;
@property (nonatomic, copy) NSString *infoHashHex;
@property (nonatomic, copy) NSString *magnetURI;

@property (nonatomic, assign) unsigned long long totalSize;
@property (nonatomic, assign) unsigned long long downloadedBytes;
@property (nonatomic, assign) unsigned long long uploadedBytes;
@property (nonatomic, assign) NSUInteger pieceLength;
@property (nonatomic, assign) NSUInteger pieceCount;
@property (nonatomic, strong) NSArray *pieceHashes; // NSArray of NSData (20 bytes each)
@property (nonatomic, strong) NSMutableIndexSet *completedPieces;

@property (nonatomic, strong) NSArray *files; // NSArray of TRFileItem
@property (nonatomic, strong) NSMutableArray *trackers; // NSMutableArray of TRTrackerItem
@property (nonatomic, strong) NSMutableArray *peers; // NSMutableArray of TRPeerItem

@property (nonatomic, assign) TRTorrentState state;
@property (nonatomic, copy) NSString *errorMessage;
@property (nonatomic, assign) double downloadSpeed;
@property (nonatomic, assign) double uploadSpeed;
@property (nonatomic, assign) BOOL isSequential;
@property (nonatomic, copy) NSString *savePath;
@property (nonatomic, strong) NSData *rawTorrentData;
@property (nonatomic, strong) NSDate *addedDate;
@property (nonatomic, strong) NSDate *completedDate;

@property (nonatomic, readonly) BOOL hasMetadata;
@property (nonatomic, readonly) double progress;
@property (nonatomic, readonly) double ratio;
@property (nonatomic, readonly) NSTimeInterval eta;
@property (nonatomic, readonly) NSString *statusString;
@property (nonatomic, readonly) NSInteger connectedPeersCount;
@property (nonatomic, readonly) NSInteger totalSeedersCount;
@property (nonatomic, readonly) NSInteger totalLeechersCount;

- (instancetype)initWithTorrentData:(NSData *)data savePath:(NSString *)path error:(NSError **)error;
- (instancetype)initWithMagnetURI:(NSString *)uri savePath:(NSString *)path error:(NSError **)error;
- (instancetype)initWithDictionary:(NSDictionary *)dict error:(NSError **)error;

- (BOOL)populateMetadataWithInfoData:(NSData *)infoData error:(NSError **)error;
- (BOOL)populateMetadataWithTorrentData:(NSData *)torrentData error:(NSError **)error;

- (NSDictionary *)dictionaryRepresentation;
- (BOOL)hasPiece:(NSUInteger)pieceIndex;
- (void)markPieceComplete:(NSUInteger)pieceIndex;
- (void)recalculateProgress;

@end
