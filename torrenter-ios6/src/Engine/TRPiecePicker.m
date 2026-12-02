#import "TRPiecePicker.h"
#import "TRPeerWire.h"

@implementation TRPiecePicker

+ (NSInteger)selectNextPieceIndexForTorrent:(TRTorrent *)torrent sequential:(BOOL)sequential inFlightPieces:(NSSet *)inFlight
{
    return [self selectNextPieceIndexForTorrent:torrent sequential:sequential inFlightPieces:inFlight peerWire:nil];
}

+ (NSInteger)selectNextPieceIndexForTorrent:(TRTorrent *)torrent sequential:(BOOL)sequential inFlightPieces:(NSSet *)inFlight peerWire:(TRPeerWire *)peerWire
{
    if (!torrent.pieceCount) return -1;

    // Check if sequential mode requested
    BOOL seq = sequential || torrent.isSequential;

    if (seq) {
        // Sequential: lowest uncompleted piece index
        for (NSUInteger i = 0; i < torrent.pieceCount; i++) {
            if (![torrent hasPiece:i] && ![inFlight containsObject:@(i)]) {
                if (peerWire && ![peerWire peerHasPiece:i]) continue;
                // Verify piece belongs to a selected file
                if ([self isPieceSelected:i forTorrent:torrent]) {
                    return (NSInteger)i;
                }
            }
        }
    } else {
        // Rarest-first / randomized pieces for swarm health
        NSMutableArray *candidates = [NSMutableArray array];
        for (NSUInteger i = 0; i < torrent.pieceCount; i++) {
            if (![torrent hasPiece:i] && ![inFlight containsObject:@(i)]) {
                if (peerWire && ![peerWire peerHasPiece:i]) continue;
                if ([self isPieceSelected:i forTorrent:torrent]) {
                    [candidates addObject:@(i)];
                }
            }
        }
        if (candidates.count) {
            NSUInteger r = arc4random_uniform((uint32_t)candidates.count);
            return [[candidates objectAtIndex:r] integerValue];
        }
    }

    return -1;
}

+ (BOOL)isPieceSelected:(NSUInteger)pieceIndex forTorrent:(TRTorrent *)torrent
{
    if (!torrent.files.count) return YES;

    unsigned long long pStart = (unsigned long long)pieceIndex * (unsigned long long)torrent.pieceLength;
    unsigned long long pEnd = pStart + torrent.pieceLength;

    for (TRFileItem *file in torrent.files) {
        unsigned long long fStart = file.offset;
        unsigned long long fEnd = file.offset + file.size;

        if (pEnd > fStart && pStart < fEnd) {
            if (file.selected) return YES;
        }
    }
    return NO;
}

@end
