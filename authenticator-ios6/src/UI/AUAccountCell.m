#import "AUAccountCell.h"
#import "AUTheme.h"
#import "AUCommon.h"
#import "AUCompatibility.h"
#import <QuartzCore/QuartzCore.h>

@interface AUAccountCell () {
    UIView *_badgeView;
    UILabel *_badgeLabel;
    UIView *_badgeGlossOverlay;
    
    UILabel *_issuerLabel;
    UILabel *_nameLabel;
    
    UIView *_lcdContainerView;
    UILabel *_codeLabel;
    
    AUProgressRingView *_ringView;
    UIButton *_hotpButton;
    
    UIView *_topHighlightLine;
    UIView *_bottomGrooveLine;
    
    NSInteger _currentTimeOffset;
}
@end

@implementation AUAccountCell

+ (CGFloat)rowHeight {
    return 74.0f;
}

- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuseIdentifier {
    self = [super initWithStyle:style reuseIdentifier:reuseIdentifier];
    if (self) {
        self.accessoryType = UITableViewCellAccessoryDetailDisclosureButton;
        self.selectionStyle = UITableViewCellSelectionStyleBlue;
        
        // 1. Monogram Brand Badge (Embossed squircle card)
        _badgeView = [[UIView alloc] initWithFrame:CGRectMake(14, 15, 44, 44)];
        _badgeView.layer.cornerRadius = 10.0f;
        _badgeView.layer.masksToBounds = YES;
        _badgeView.layer.borderWidth = 1.0f;
        _badgeView.layer.borderColor = [UIColor colorWithWhite:0.0 alpha:0.25].CGColor;
        [self.contentView addSubview:_badgeView];
        
        _badgeLabel = [[UILabel alloc] initWithFrame:_badgeView.bounds];
        _badgeLabel.backgroundColor = [UIColor clearColor];
        _badgeLabel.textColor = [UIColor whiteColor];
        _badgeLabel.font = [UIFont boldSystemFontOfSize:17.0f];
        _badgeLabel.textAlignment = UITextAlignmentCenter;
        _badgeLabel.shadowColor = [UIColor colorWithWhite:0.0 alpha:0.5];
        _badgeLabel.shadowOffset = CGSizeMake(0, -1);
        [_badgeView addSubview:_badgeLabel];
        
        // Specular gloss strip on top half of badge
        _badgeGlossOverlay = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 44, 22)];
        _badgeGlossOverlay.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.20];
        _badgeGlossOverlay.userInteractionEnabled = NO;
        [_badgeView addSubview:_badgeGlossOverlay];
        
        // 2. Issuer Service Title
        _issuerLabel = [[UILabel alloc] init];
        _issuerLabel.backgroundColor = [UIColor clearColor];
        _issuerLabel.font = [UIFont boldSystemFontOfSize:17.0f];
        [self.contentView addSubview:_issuerLabel];
        
        // 3. Account / Email Subtitle
        _nameLabel = [[UILabel alloc] init];
        _nameLabel.backgroundColor = [UIColor clearColor];
        _nameLabel.font = [UIFont systemFontOfSize:13.0f];
        [self.contentView addSubview:_nameLabel];
        
        // 4. Hardware LCD Recessed Readout Bezel
        _lcdContainerView = [[UIView alloc] init];
        _lcdContainerView.layer.cornerRadius = 6.0f;
        _lcdContainerView.layer.masksToBounds = YES;
        _lcdContainerView.layer.borderWidth = 1.0f;
        [self.contentView addSubview:_lcdContainerView];
        
        _codeLabel = [[UILabel alloc] init];
        _codeLabel.backgroundColor = [UIColor clearColor];
        _codeLabel.font = [UIFont boldSystemFontOfSize:(UI_USER_INTERFACE_IDIOM() == UIUserInterfaceIdiomPad ? 23.0f : 20.0f)];
        _codeLabel.textAlignment = UITextAlignmentCenter;
        [_lcdContainerView addSubview:_codeLabel];
        
        // 5. Precision Countdown Arc
        _ringView = [[AUProgressRingView alloc] initWithFrame:CGRectMake(0, 0, 34, 34)];
        [self.contentView addSubview:_ringView];
        
        // 6. HOTP Refresh Button
        _hotpButton = [UIButton buttonWithType:UIButtonTypeCustom];
        _hotpButton.frame = CGRectMake(0, 0, 36, 36);
        [_hotpButton setTitle:@"↻" forState:UIControlStateNormal];
        _hotpButton.titleLabel.font = [UIFont boldSystemFontOfSize:22.0f];
        [_hotpButton addTarget:self action:@selector(hotpButtonTapped:) forControlEvents:UIControlEventTouchUpInside];
        _hotpButton.hidden = YES;
        [self.contentView addSubview:_hotpButton];
        
        // Top 1px highlight line for 3D depth
        _topHighlightLine = [[UIView alloc] initWithFrame:CGRectZero];
        _topHighlightLine.userInteractionEnabled = NO;
        [self.contentView addSubview:_topHighlightLine];
        
        // Bottom 1px dark groove
        _bottomGrooveLine = [[UIView alloc] initWithFrame:CGRectZero];
        _bottomGrooveLine.userInteractionEnabled = NO;
        [self.contentView addSubview:_bottomGrooveLine];
        
        [self applyTheme];
        [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(applyTheme) name:AUThemeDidChangeNotification object:nil];
    }
    return self;
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)applyTheme {
    AUTheme *th = [AUTheme sharedTheme];
    
    self.backgroundColor = [th cellBackgroundColor];
    self.contentView.backgroundColor = [th cellBackgroundColor];
    
    _issuerLabel.textColor = [th primaryTextColor];
    _issuerLabel.shadowColor = [th textShadowColor];
    _issuerLabel.shadowOffset = [th textShadowOffset];
    
    _nameLabel.textColor = [th secondaryTextColor];
    _nameLabel.shadowColor = [th textShadowColor];
    _nameLabel.shadowOffset = [th textShadowOffset];
    
    _lcdContainerView.backgroundColor = [th lcdContainerBackgroundColor];
    _lcdContainerView.layer.borderColor = [th lcdContainerBorderColor].CGColor;
    
    _codeLabel.textColor = [th lcdDigitColor];
    _codeLabel.shadowColor = [th lcdDigitShadowColor];
    _codeLabel.shadowOffset = [th lcdDigitShadowOffset];
    
    [_hotpButton setTitleColor:[th ringNormalColor] forState:UIControlStateNormal];
    
    _topHighlightLine.backgroundColor = [th cellCardTopHighlightColor];
    _bottomGrooveLine.backgroundColor = [th separatorColor];
    
    [_ringView setNeedsDisplay];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    
    CGFloat contentWidth = self.contentView.bounds.size.width;
    CGFloat contentHeight = self.contentView.bounds.size.height;
    
    _topHighlightLine.frame = CGRectMake(0, 0, contentWidth, 1.0f);
    _bottomGrooveLine.frame = CGRectMake(0, contentHeight - 1.0f, contentWidth, 1.0f);
    
    // Badge at left
    _badgeView.frame = CGRectMake(14, (contentHeight - 44) / 2.0f, 44, 44);
    _badgeLabel.frame = _badgeView.bounds;
    
    // Right accessory gap
    CGFloat rightMargin = 8.0f;
    CGFloat timerX = contentWidth - rightMargin - 34;
    _ringView.frame = CGRectMake(timerX, (contentHeight - 34) / 2.0f, 34, 34);
    _hotpButton.frame = CGRectMake(timerX - 1, (contentHeight - 36) / 2.0f, 36, 36);
    
    // LCD Display container
    CGFloat lcdW = (UI_USER_INTERFACE_IDIOM() == UIUserInterfaceIdiomPad) ? 142.0f : 124.0f;
    CGFloat lcdH = 38.0f;
    CGFloat lcdX = timerX - lcdW - 10.0f;
    _lcdContainerView.frame = CGRectMake(lcdX, (contentHeight - lcdH) / 2.0f, lcdW, lcdH);
    _codeLabel.frame = _lcdContainerView.bounds;
    
    // Text labels
    CGFloat textX = CGRectGetMaxX(_badgeView.frame) + 12.0f;
    CGFloat textWidth = lcdX - textX - 8.0f;
    if (textWidth < 50.0f) textWidth = 50.0f;
    
    _issuerLabel.frame = CGRectMake(textX, 15, textWidth, 22);
    _nameLabel.frame = CGRectMake(textX, 39, textWidth, 18);
}

- (void)configureWithAccount:(AUAccount *)account
                  timeOffset:(NSInteger)timeOffset
                   hideCodes:(BOOL)hideCodes {
    _account = account;
    _currentTimeOffset = timeOffset;
    _isCodeHidden = hideCodes;
    
    _issuerLabel.text = account.displayName;
    _nameLabel.text = account.name ?: @"";
    _badgeLabel.text = [account badgeMonogram];
    _badgeView.backgroundColor = [account badgeColor];
    
    if (account.type == AUAccountTypeHOTP) {
        _ringView.hidden = YES;
        _hotpButton.hidden = NO;
    } else {
        _ringView.hidden = NO;
        _hotpButton.hidden = YES;
    }
    
    [self updateTimerWithTimeOffset:timeOffset];
}

- (void)updateTimerWithTimeOffset:(NSInteger)timeOffset {
    _currentTimeOffset = timeOffset;
    
    if (!self.account) return;
    
    if (self.isCodeHidden) {
        _codeLabel.text = @"••••••";
    } else {
        _codeLabel.text = [self.account formattedCurrentCodeWithOffset:timeOffset];
    }
    
    if (self.account.type == AUAccountTypeTOTP) {
        CGFloat progress = [self.account progressFractionWithOffset:timeOffset];
        NSUInteger remaining = [self.account remainingSecondsWithOffset:timeOffset];
        [_ringView setProgress:progress remainingSeconds:remaining animated:NO];
    }
}

- (void)hotpButtonTapped:(id)sender {
    if ([self.delegate respondsToSelector:@selector(accountCellDidTapRefreshHOTP:)]) {
        [self.delegate accountCellDidTapRefreshHOTP:self];
    }
}

@end
