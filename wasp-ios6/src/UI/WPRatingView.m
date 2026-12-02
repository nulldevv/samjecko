// WPRatingView.m - Skeuomorphic 5-star interactive rating control.
#import "WPRatingView.h"
#import "WPTheme.h"

@interface WPRatingView () {
    UIImageView *_starImageViews[5];
}
@end

@implementation WPRatingView

- (instancetype)initWithFrame:(CGRect)frame
{
    self = [super initWithFrame:frame];
    if (self) {
        self.userInteractionEnabled = YES;
        self.backgroundColor = [UIColor clearColor];

        CGFloat starSize = 22.0;
        CGFloat spacing = 6.0;

        for (int i = 0; i < 5; i++) {
            UIImageView *iv = [[UIImageView alloc] initWithFrame:CGRectMake(i * (starSize + spacing), 0, starSize, starSize)];
            iv.contentMode = UIViewContentModeScaleAspectFit;
            iv.image = [WPTheme starImageFilled:NO];
            [self addSubview:iv];
            _starImageViews[i] = iv;
        }

        UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(handleTap:)];
        [self addGestureRecognizer:tap];

        UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(handlePan:)];
        [self addGestureRecognizer:pan];
    }
    return self;
}

- (CGSize)sizeThatFits:(CGSize)size
{
    CGFloat starSize = 22.0;
    CGFloat spacing = 6.0;
    return CGSizeMake(5 * starSize + 4 * spacing, starSize);
}

- (void)setRating:(NSInteger)rating
{
    if (rating < 0) rating = 0;
    if (rating > 5) rating = 5;
    _rating = rating;

    for (int i = 0; i < 5; i++) {
        _starImageViews[i].image = [WPTheme starImageFilled:(i < rating)];
    }
}

- (void)handleTap:(UITapGestureRecognizer *)gesture
{
    CGPoint p = [gesture locationInView:self];
    [self updateRatingWithPoint:p];
}

- (void)handlePan:(UIPanGestureRecognizer *)gesture
{
    CGPoint p = [gesture locationInView:self];
    [self updateRatingWithPoint:p];
}

- (void)updateRatingWithPoint:(CGPoint)p
{
    CGFloat totalW = self.bounds.size.width;
    if (totalW <= 0) return;

    CGFloat frac = p.x / totalW;
    NSInteger newRating = (NSInteger)ceil(frac * 5.0);
    if (newRating < 0) newRating = 0;
    if (newRating > 5) newRating = 5;

    // Tapping the same star can toggle it off to 0
    if (newRating == self.rating && p.x < (totalW / 5.0)) {
        newRating = 0;
    }

    if (newRating != self.rating) {
        self.rating = newRating;
        if ([self.delegate respondsToSelector:@selector(ratingView:didChangeRating:)]) {
            [self.delegate ratingView:self didChangeRating:newRating];
        }
    }
}

@end
