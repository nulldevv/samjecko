#import "TRDiskManager.h"
#import "TRCommon.h"
#import <fcntl.h>
#import <unistd.h>
#import <sys/stat.h>

@implementation TRDiskManager

+ (instancetype)sharedManager
{
    static TRDiskManager *shared;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        shared = [[TRDiskManager alloc] init];
    });
    return shared;
}

- (NSString *)basePathForTorrent:(TRTorrent *)torrent
{
    return torrent.savePath ?: NSTemporaryDirectory();
}

- (NSString *)absolutePathForFile:(TRFileItem *)file inTorrent:(TRTorrent *)torrent
{
    NSString *base = [self basePathForTorrent:torrent];
    if (torrent.files.count > 1) {
        NSString *dirName = torrent.name.length ? torrent.name : @"Torrent";
        return [[base stringByAppendingPathComponent:dirName] stringByAppendingPathComponent:file.path];
    } else {
        return [base stringByAppendingPathComponent:(file.name ?: torrent.name)];
    }
}

- (BOOL)prepareStorageForTorrent:(TRTorrent *)torrent error:(NSError **)error
{
    NSFileManager *fm = [NSFileManager defaultManager];
    for (TRFileItem *file in torrent.files) {
        NSString *absPath = [self absolutePathForFile:file inTorrent:torrent];
        NSString *parentDir = [absPath stringByDeletingLastPathComponent];
        if (![fm fileExistsAtPath:parentDir]) {
            if (![fm createDirectoryAtPath:parentDir withIntermediateDirectories:YES attributes:nil error:error]) {
                return NO;
            }
        }
        if (![fm fileExistsAtPath:absPath]) {
            // Create empty file
            int fd = open([absPath UTF8String], O_CREAT | O_WRONLY, 0644);
            if (fd >= 0) {
                close(fd);
            }
        }
    }
    return YES;
}

- (BOOL)writeBlockData:(NSData *)data forTorrent:(TRTorrent *)torrent pieceIndex:(NSUInteger)pieceIndex offset:(NSUInteger)offset error:(NSError **)error
{
    if (!data.length || pieceIndex >= torrent.pieceCount) return NO;

    unsigned long long globalOffset = (unsigned long long)pieceIndex * (unsigned long long)torrent.pieceLength + (unsigned long long)offset;
    const unsigned char *srcBytes = (const unsigned char *)data.bytes;
    NSUInteger bytesRemaining = data.length;
    NSUInteger srcPos = 0;

    for (TRFileItem *file in torrent.files) {
        if (!file.selected) continue;

        unsigned long long fileStart = file.offset;
        unsigned long long fileEnd = file.offset + file.size;

        if (globalOffset + srcPos >= fileEnd) {
            // Beyond this file
            continue;
        }

        if (globalOffset + srcPos < fileStart) {
            // Before this file
            break;
        }

        unsigned long long inGlobal = globalOffset + srcPos;
        unsigned long long inFileOffset = inGlobal - fileStart;
        unsigned long long spaceInFile = fileEnd - inGlobal;
        NSUInteger chunkToWrite = (NSUInteger)MIN((unsigned long long)bytesRemaining, spaceInFile);

        NSString *filePath = [self absolutePathForFile:file inTorrent:torrent];
        NSString *parentDir = [filePath stringByDeletingLastPathComponent];
        if (![[NSFileManager defaultManager] fileExistsAtPath:parentDir]) {
            [[NSFileManager defaultManager] createDirectoryAtPath:parentDir withIntermediateDirectories:YES attributes:nil error:nil];
        }
        int fd = open([filePath UTF8String], O_WRONLY | O_CREAT, 0644);
        if (fd < 0) {
            TRLog(@"[DiskManager] open failed for write %@: %s", filePath, strerror(errno));
            if (error) *error = TRMakeError(TRErrorDiskIO, [NSString stringWithFormat:@"Failed to open file: %@", filePath]);
            return NO;
        }

        if (lseek(fd, (off_t)inFileOffset, SEEK_SET) == (off_t)-1) {
            TRLog(@"[DiskManager] write lseek failed for %@ at offset %llu: %s", filePath, inFileOffset, strerror(errno));
            close(fd);
            if (error) *error = TRMakeError(TRErrorDiskIO, @"Seek failed");
            return NO;
        }

        NSUInteger writtenSoFar = 0;
        BOOL writeError = NO;
        while (writtenSoFar < chunkToWrite) {
            ssize_t w = write(fd, srcBytes + srcPos + writtenSoFar, chunkToWrite - writtenSoFar);
            if (w < 0) {
                if (errno == EINTR) continue;
                TRLog(@"[DiskManager] write failed for %@: %s", filePath, strerror(errno));
                writeError = YES;
                break;
            }
            writtenSoFar += (NSUInteger)w;
        }
        close(fd);

        if (writeError || writtenSoFar != chunkToWrite) {
            if (error) *error = TRMakeError(TRErrorDiskIO, @"Disk write failed");
            return NO;
        }

        srcPos += chunkToWrite;
        bytesRemaining -= chunkToWrite;

        if (bytesRemaining == 0) break;
    }

    if (bytesRemaining > 0) {
        if (error) *error = TRMakeError(TRErrorDiskIO, [NSString stringWithFormat:@"Incomplete write: %lu unmapped bytes", (unsigned long)bytesRemaining]);
        TRLog(@"[DiskManager] Incomplete write: %lu unmapped bytes for piece %lu offset %lu (files count=%lu)", (unsigned long)bytesRemaining, (unsigned long)pieceIndex, (unsigned long)offset, (unsigned long)torrent.files.count);
        return NO;
    }

    return YES;
}

- (NSData *)readPieceDataForTorrent:(TRTorrent *)torrent pieceIndex:(NSUInteger)pieceIndex error:(NSError **)error
{
    if (pieceIndex >= torrent.pieceCount) return nil;

    unsigned long long globalOffset = (unsigned long long)pieceIndex * (unsigned long long)torrent.pieceLength;
    unsigned long long pieceLen = torrent.pieceLength;
    if (pieceIndex == torrent.pieceCount - 1) {
        unsigned long long remainder = torrent.totalSize % torrent.pieceLength;
        pieceLen = (remainder == 0) ? torrent.pieceLength : remainder;
    }

    NSMutableData *result = [NSMutableData dataWithLength:(NSUInteger)pieceLen];
    unsigned char *dst = (unsigned char *)result.mutableBytes;
    NSUInteger bytesNeeded = (NSUInteger)pieceLen;
    NSUInteger dstPos = 0;

    for (TRFileItem *file in torrent.files) {
        unsigned long long fileStart = file.offset;
        unsigned long long fileEnd = file.offset + file.size;

        if (globalOffset + dstPos >= fileEnd) continue;
        if (globalOffset + dstPos < fileStart) break;

        unsigned long long inGlobal = globalOffset + dstPos;
        unsigned long long inFileOffset = inGlobal - fileStart;
        unsigned long long spaceInFile = fileEnd - inGlobal;
        NSUInteger chunkToRead = (NSUInteger)MIN((unsigned long long)bytesNeeded, spaceInFile);

        NSString *filePath = [self absolutePathForFile:file inTorrent:torrent];
        int fd = open([filePath UTF8String], O_RDONLY);
        if (fd >= 0) {
            if (lseek(fd, (off_t)inFileOffset, SEEK_SET) == (off_t)-1) {
                TRLog(@"[DiskManager] read lseek failed for %@ at offset %llu: %s", filePath, inFileOffset, strerror(errno));
            } else {
                NSUInteger readSoFar = 0;
                while (readSoFar < chunkToRead) {
                    ssize_t r = read(fd, dst + dstPos + readSoFar, chunkToRead - readSoFar);
                    if (r < 0) {
                        if (errno == EINTR) continue;
                        TRLog(@"[DiskManager] read failed for %@ at offset %llu: %s", filePath, inFileOffset + readSoFar, strerror(errno));
                        break;
                    }
                    if (r == 0) {
                        TRLog(@"[DiskManager] read EOF early for %@ at offset %llu (needed %lu, got %lu)", filePath, inFileOffset + readSoFar, (unsigned long)chunkToRead, (unsigned long)readSoFar);
                        break;
                    }
                    readSoFar += (NSUInteger)r;
                }
            }
            close(fd);
        } else {
            TRLog(@"[DiskManager] open failed for read %@: %s", filePath, strerror(errno));
        }

        dstPos += chunkToRead;
        bytesNeeded -= chunkToRead;

        if (bytesNeeded == 0) break;
    }

    return [result copy];
}

- (BOOL)verifyPieceForTorrent:(TRTorrent *)torrent pieceIndex:(NSUInteger)pieceIndex
{
    if (pieceIndex >= torrent.pieceCount || pieceIndex >= torrent.pieceHashes.count) return NO;

    NSData *data = [self readPieceDataForTorrent:torrent pieceIndex:pieceIndex error:nil];
    if (!data.length) return NO;

    NSData *computedHash = TRSHA1(data);
    NSData *expectedHash = torrent.pieceHashes[pieceIndex];
    BOOL match = [computedHash isEqualToData:expectedHash];
    if (!match) {
        TRLog(@"[Verify] Piece %lu mismatch: computed=%@ expected=%@ (len=%lu)", (unsigned long)pieceIndex, TRHexString(computedHash), TRHexString(expectedHash), (unsigned long)data.length);
    }

    return match;
}

- (void)verifyAllPiecesForTorrent:(TRTorrent *)torrent progress:(void (^)(double progress))progressBlock completion:(void (^)(BOOL complete, NSError *error))completionBlock
{
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        torrent.state = TRTorrentStateChecking;
        NSUInteger total = torrent.pieceCount;
        NSUInteger verified = 0;

        for (NSUInteger i = 0; i < total; i++) {
            BOOL ok = [self verifyPieceForTorrent:torrent pieceIndex:i];
            if (ok) {
                [torrent markPieceComplete:i];
                verified++;
            }
            if (progressBlock && total > 0) {
                double p = (double)(i + 1) / (double)total;
                TRMain(^{
                    progressBlock(p);
                });
            }
        }

        TRMain(^{
            [torrent recalculateProgress];
            if (torrent.completedPieces.count == torrent.pieceCount && torrent.pieceCount > 0) {
                torrent.state = TRTorrentStateCompleted;
            } else {
                torrent.state = TRTorrentStatePaused;
            }
            if (completionBlock) {
                completionBlock(torrent.completedPieces.count == torrent.pieceCount, nil);
            }
        });
    });
}

- (BOOL)removeFilesForTorrent:(TRTorrent *)torrent deleteData:(BOOL)deleteData error:(NSError **)error
{
    if (!deleteData) return YES;
    NSFileManager *fm = [NSFileManager defaultManager];
    for (TRFileItem *file in torrent.files) {
        NSString *absPath = [self absolutePathForFile:file inTorrent:torrent];
        if ([fm fileExistsAtPath:absPath]) {
            [fm removeItemAtPath:absPath error:error];
        }
    }
    return YES;
}

@end
