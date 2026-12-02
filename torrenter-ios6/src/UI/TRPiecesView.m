#import "TRPiecesView.h"
#import "TRTheme.h"

@implementation TRPiecesView

- (instancetype)initWithFrame:(CGRect)frame
{
    self = [super initWithFrame:frame];
    if (self) {
        self.backgroundColor = [UIColor clearColor];
        self.contentMode = UIViewContentModeRedraw;
    }
    return self;
}

- (void)setTorrent:(TRTorrent *)torrent
{
    _torrent = torrent;
    [self setNeedsDisplay];
}

- (void)drawRect:(CGRect)rect
{
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    if (!_torrent || !_torrent.pieceCount) {
        [[UIColor darkGrayColor] setFill];
        UIRectFill(rect);
        return;
    }

    NSUInteger count = _torrent.pieceCount;
    CGFloat w = rect.size.width;
    CGFloat h = rect.size.height;

    // Draw background track
    [[UIColor colorWithWhite:0.25 alpha:0.3] setFill];
    UIRectFill(rect);

    UIColor *doneColor = [[TRTheme shared] emeraldColor];
    [doneColor setFill];

    CGFloat pieceWidth = w / (CGFloat)count;
    if (pieceWidth >= 1.0) {
        for (NSUInteger i = 0; i < count; i++) {
            if ([_torrent hasPiece:i]) {
                CGRect pRect = CGRectMake(i * pieceWidth, 0, ceil(pieceWidth), h);
                UIRectFill(pRect);
            }
        }
    } else {
        // Aggregate columns into pixels
        int pixelCols = (int)ceil(w);
        for (int x = 0; x < pixelCols; x++) {
            NSUInteger startPiece = (NSUInteger)((CGFloat)x * (CGFloat)count / w);
            NSUInteger endPiece = (NSUInteger)((CGFloat)(x + 1) * (CGFloat)count / w);
            if (endPiece <= startPiece) endPiece = startPiece + 1;
            if (endPiece > count) endPiece = count;

            NSUInteger doneInCol = 0;
            for (NSUInteger p = startPiece; p < endPiece; p++) {
                if ([_torrent hasPiece:p]) doneInCol++;
            }

            if (doneInCol > 0) {
                CGFloat frac = (CGFloat)doneInCol / (CGFloat)(endPiece - startPiece);
                CGContextSetFillColorWithColor(ctx, [doneColor colorWithAlphaComponent:frac].CGColor);
                UIRectFill(CGRectMake(x, 0, 1, h));
            }
        }
    }

    // Outer subtle border
    [[UIColor colorWithWhite:0.0 alpha:0.3] setStroke];
    CGContextStrokeRect(ctx, CGRectInset(rect, 0.5, 0.5));
}

@end
