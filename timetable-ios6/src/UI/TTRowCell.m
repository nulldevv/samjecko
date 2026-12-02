#import "TTRowCell.h"
#import <QuartzCore/QuartzCore.h>
#import "TNCommon.h"

const CGFloat TTRowHeight = 58;

@implementation TTRowCell

- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuseIdentifier
{
    self = [super initWithStyle:UITableViewCellStyleDefault reuseIdentifier:reuseIdentifier];
    if (!self) return nil;
    self.selectionStyle = UITableViewCellSelectionStyleBlue;

    _badgeLabel = [[UILabel alloc] init];
    _badgeLabel.textAlignment = UITextAlignmentCenter;
    _badgeLabel.font = [UIFont boldSystemFontOfSize:15];
    _badgeLabel.adjustsFontSizeToFitWidth = YES;
    TNMinimumScale(_badgeLabel, 0.6);
    _badgeLabel.layer.cornerRadius = 6;
    _badgeLabel.clipsToBounds = YES;
    [self.contentView addSubview:_badgeLabel];

    _primaryLabel = [[UILabel alloc] init];
    _primaryLabel.font = [UIFont boldSystemFontOfSize:16];
    _primaryLabel.backgroundColor = [UIColor clearColor];
    _primaryLabel.lineBreakMode = UILineBreakModeTailTruncation;
    [self.contentView addSubview:_primaryLabel];

    _secondaryLabel = [[UILabel alloc] init];
    _secondaryLabel.font = [UIFont systemFontOfSize:13];
    _secondaryLabel.textColor = [UIColor grayColor];
    _secondaryLabel.backgroundColor = [UIColor clearColor];
    _secondaryLabel.lineBreakMode = UILineBreakModeTailTruncation;
    [self.contentView addSubview:_secondaryLabel];

    _timeLabel = [[UILabel alloc] init];
    _timeLabel.font = [UIFont boldSystemFontOfSize:19];
    _timeLabel.textAlignment = UITextAlignmentRight;
    _timeLabel.backgroundColor = [UIColor clearColor];
    _timeLabel.adjustsFontSizeToFitWidth = YES;
    TNMinimumScale(_timeLabel, 0.6);
    [self.contentView addSubview:_timeLabel];

    _statusLabel = [[UILabel alloc] init];
    _statusLabel.font = [UIFont boldSystemFontOfSize:12];
    _statusLabel.textAlignment = UITextAlignmentRight;
    _statusLabel.backgroundColor = [UIColor clearColor];
    _statusLabel.adjustsFontSizeToFitWidth = YES;
    TNMinimumScale(_statusLabel, 0.6);
    [self.contentView addSubview:_statusLabel];
    return self;
}

- (void)setBadge:(NSString *)text color:(UIColor *)color textColor:(UIColor *)textColor
{
    self.badgeLabel.text = text;
    self.badgeLabel.backgroundColor = color ?: [UIColor grayColor];
    self.badgeLabel.textColor = textColor ?: [UIColor whiteColor];
}

- (void)setTime:(NSString *)time struck:(BOOL)struck status:(NSString *)status statusColor:(UIColor *)statusColor
{
    self.timeLabel.text = time;
    self.timeLabel.textColor = struck ? [UIColor grayColor] : [UIColor blackColor];
    self.statusLabel.text = status;
    self.statusLabel.textColor = statusColor ?: [UIColor grayColor];
}

- (void)layoutSubviews
{
    [super layoutSubviews];
    CGRect b = self.contentView.bounds;
    CGFloat h = b.size.height;
    CGFloat timeWidth = 84;
    self.badgeLabel.frame = CGRectMake(10, (h - 30) / 2, 56, 30);
    self.timeLabel.frame = CGRectMake(b.size.width - timeWidth - 8, 8, timeWidth, 24);
    self.statusLabel.frame = CGRectMake(b.size.width - timeWidth - 8, 33, timeWidth, 16);
    CGFloat x = 76;
    CGFloat w = MAX(40, b.size.width - x - timeWidth - 14);
    self.primaryLabel.frame = CGRectMake(x, 9, w, 21);
    self.secondaryLabel.frame = CGRectMake(x, 31, w, 18);
}

- (void)prepareForReuse
{
    [super prepareForReuse];
    self.badgeLabel.text = nil;
    self.primaryLabel.text = nil;
    self.secondaryLabel.text = nil;
    self.timeLabel.text = nil;
    self.statusLabel.text = nil;
}

@end

