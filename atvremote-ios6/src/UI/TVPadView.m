#import "TVPadView.h"
#import "TVIcons.h"
#import <QuartzCore/QuartzCore.h>

@implementation TVPadView

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.backgroundColor = [UIColor clearColor];
        [self setupButtons];
    }
    return self;
}

- (UIButton *)createRemoteButtonWithTitle:(NSString *)title image:(UIImage *)img frame:(CGRect)frame key:(TVKeyCode)key isRound:(BOOL)round {
    UIButton *btn = [UIButton buttonWithType:UIButtonTypeCustom];
    btn.frame = frame;
    if (img) [btn setImage:img forState:UIControlStateNormal];
    if (title) {
        [btn setTitle:title forState:UIControlStateNormal];
        [btn setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
        [btn setTitleColor:[UIColor colorWithRed:0.2 green:0.8 blue:1.0 alpha:1.0] forState:UIControlStateHighlighted];
    }
    btn.titleLabel.font = [UIFont boldSystemFontOfSize:18.0];
    btn.tag = key;
    
    btn.backgroundColor = [UIColor colorWithRed:0.20 green:0.21 blue:0.24 alpha:1.0];
    btn.layer.borderColor = [UIColor colorWithWhite:0.35 alpha:1.0].CGColor;
    btn.layer.borderWidth = 1.5;
    if (round) {
        btn.layer.cornerRadius = frame.size.width / 2.0;
    } else {
        btn.layer.cornerRadius = 8.0;
    }
    btn.layer.shadowColor = [UIColor blackColor].CGColor;
    btn.layer.shadowOpacity = 0.4;
    btn.layer.shadowOffset = CGSizeMake(0, 2);
    btn.layer.shadowRadius = 3.0;
    
    [btn addTarget:self action:@selector(buttonTapped:) forControlEvents:UIControlEventTouchUpInside];
    return btn;
}

- (void)setupButtons {
    CGFloat w = self.bounds.size.width;
    CGFloat h = self.bounds.size.height;
    CGFloat cx = w / 2.0;
    CGFloat cy = h / 2.0;
    
    CGFloat btnSize = 56.0;
    CGFloat centerSize = 64.0;
    CGFloat offset = 64.0;
    CGSize arrowSz = CGSizeMake(24, 24);
    UIColor *white = [UIColor whiteColor];
    
    // Up
    UIButton *upBtn = [self createRemoteButtonWithTitle:nil image:[TVIcons arrowIcon:TVArrowDirectionUp size:arrowSz color:white] frame:CGRectMake(cx - btnSize / 2.0, cy - offset - btnSize / 2.0, btnSize, btnSize) key:TVKeyCodeUp isRound:NO];
    [self addSubview:upBtn];
    
    // Down
    UIButton *downBtn = [self createRemoteButtonWithTitle:nil image:[TVIcons arrowIcon:TVArrowDirectionDown size:arrowSz color:white] frame:CGRectMake(cx - btnSize / 2.0, cy + offset - btnSize / 2.0, btnSize, btnSize) key:TVKeyCodeDown isRound:NO];
    [self addSubview:downBtn];
    
    // Left
    UIButton *leftBtn = [self createRemoteButtonWithTitle:nil image:[TVIcons arrowIcon:TVArrowDirectionLeft size:arrowSz color:white] frame:CGRectMake(cx - offset - btnSize / 2.0, cy - btnSize / 2.0, btnSize, btnSize) key:TVKeyCodeLeft isRound:NO];
    [self addSubview:leftBtn];
    
    // Right
    UIButton *rightBtn = [self createRemoteButtonWithTitle:nil image:[TVIcons arrowIcon:TVArrowDirectionRight size:arrowSz color:white] frame:CGRectMake(cx + offset - btnSize / 2.0, cy - btnSize / 2.0, btnSize, btnSize) key:TVKeyCodeRight isRound:NO];
    [self addSubview:rightBtn];
    
    // Center OK
    UIButton *centerBtn = [self createRemoteButtonWithTitle:@"OK" image:nil frame:CGRectMake(cx - centerSize / 2.0, cy - centerSize / 2.0, centerSize, centerSize) key:TVKeyCodeCenter isRound:YES];
    centerBtn.backgroundColor = [UIColor colorWithRed:0.28 green:0.29 blue:0.33 alpha:1.0];
    centerBtn.titleLabel.font = [UIFont boldSystemFontOfSize:19.0];
    [self addSubview:centerBtn];
}

- (void)buttonTapped:(UIButton *)sender {
    if ([self.delegate respondsToSelector:@selector(tvPadDidPressKey:)]) {
        [self.delegate tvPadDidPressKey:(TVKeyCode)sender.tag];
    }
}

@end
