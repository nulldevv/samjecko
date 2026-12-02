#import <Foundation/Foundation.h>
#import "TRTorrent.h"

@interface TRDiskManager : NSObject

+ (instancetype)sharedManager;

// Prepares destination folder and file structures
- (BOOL)prepareStorageForTorrent:(TRTorrent *)torrent error:(NSError **)error;

// Writes a block of data (16KB typical) for a piece
- (BOOL)writeBlockData:(NSData *)data forTorrent:(TRTorrent *)torrent pieceIndex:(NSUInteger)pieceIndex offset:(NSUInteger)offset error:(NSError **)error;

// Reads an entire piece into memory for verification or uploading
- (NSData *)readPieceDataForTorrent:(TRTorrent *)torrent pieceIndex:(NSUInteger)pieceIndex error:(NSError **)error;

// Verifies a piece by comparing its SHA-1 hash to the expected hash in torrent.pieceHashes
- (BOOL)verifyPieceForTorrent:(TRTorrent *)torrent pieceIndex:(NSUInteger)pieceIndex;

// Rechecks all pieces on disk for a torrent (background hashing)
- (void)verifyAllPiecesForTorrent:(TRTorrent *)torrent progress:(void (^)(double progress))progressBlock completion:(void (^)(BOOL complete, NSError *error))completionBlock;

// Removes torrent files from disk
- (BOOL)removeFilesForTorrent:(TRTorrent *)torrent deleteData:(BOOL)deleteData error:(NSError **)error;

// Path to a file on disk
- (NSString *)absolutePathForFile:(TRFileItem *)file inTorrent:(TRTorrent *)torrent;

@end
