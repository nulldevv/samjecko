// WPVolumeSlider.m - Skeuomorphic metallic volume slider for iOS 6.
#import "WPVolumeSlider.h"
#import "WPTheme.h"

@implementation WPVolumeSlider

- (instancetype)initWithFrame:(CGRect)frame
{
    self = [super initWithFrame:frame];
    if (self) {
        [self setupAppearance];
    }
    return self;
}

- (void)awakeFromNib
{
    [super awakeFromNib];
    [self setupAppearance];
}

- (void)setupAppearance
{
    [self setThumbImage:[WPTheme metallicSliderThumb] forState:UIControlStateNormal];
    [self setThumbImage:[WPTheme metallicSliderThumb] forState:UIControlStateHighlighted];
    [self setMinimumTrackImage:[WPTheme sliderTrackMinimum] forState:UIControlStateNormal];
    [self setMaximumTrackImage:[WPTheme sliderTrackMaximum] forState:UIControlStateNormal];
    self.continuous = YES;
}

@end
