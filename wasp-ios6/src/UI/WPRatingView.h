// WPRatingView.h - Skeuomorphic 5-star interactive rating control.
#import <UIKit/UIKit.h>

@protocol WPRatingViewDelegate <NSObject>
- (void)ratingView:(id)ratingView didChangeRating:(NSInteger)rating;
@end

@interface WPRatingView : UIView

@property (nonatomic, weak) id<WPRatingViewDelegate> delegate;
@property (nonatomic, assign) NSInteger rating; // 0 to 5

@end
