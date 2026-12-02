#pragma clang diagnostic ignored "-Wunguarded-availability"
#import "TSNodeCell.h"
#import "TSTheme.h"
#import "TSCommon.h"

@interface TSNodeCell ()
@property (nonatomic, strong) UIImageView *osIconView;
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UILabel *subtitleLabel;
@property (nonatomic, strong) UILabel *ipLabel;
@property (nonatomic, strong) UIImageView *statusBadgeView;
@property (nonatomic, strong) UIImageView *exitBadgeView;
@property (nonatomic, strong) UIImageView *sshBadgeView;
@end

@implementation TSNodeCell

- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuseIdentifier
{
    self = [super initWithStyle:style reuseIdentifier:reuseIdentifier];
    if (self) {
        self.accessoryType = UITableViewCellAccessoryDisclosureIndicator;

        _osIconView = [[UIImageView alloc] initWithFrame:CGRectMake(10, 10, 32, 32)];
        _osIconView.contentMode = UIViewContentModeCenter;
        [self.contentView addSubview:_osIconView];

        _titleLabel = [[UILabel alloc] init];
        _titleLabel.font = [UIFont boldSystemFontOfSize:15];
        _titleLabel.backgroundColor = [UIColor clearColor];
        [self.contentView addSubview:_titleLabel];

        _subtitleLabel = [[UILabel alloc] init];
        _subtitleLabel.font = [UIFont systemFontOfSize:12];
        _subtitleLabel.backgroundColor = [UIColor clearColor];
        [self.contentView addSubview:_subtitleLabel];

        _ipLabel = [[UILabel alloc] init];
        _ipLabel.font = [UIFont fontWithName:@"Courier" size:12] ?: [UIFont systemFontOfSize:12];
        _ipLabel.backgroundColor = [UIColor clearColor];
        [self.contentView addSubview:_ipLabel];

        _statusBadgeView = [[UIImageView alloc] init];
        [self.contentView addSubview:_statusBadgeView];

        _exitBadgeView = [[UIImageView alloc] init];
        [self.contentView addSubview:_exitBadgeView];

        _sshBadgeView = [[UIImageView alloc] init];
        [self.contentView addSubview:_sshBadgeView];
    }
    return self;
}

- (void)configureWithNode:(TSNode *)node
{
    TSTheme *theme = [TSTheme shared];
    self.backgroundColor = [theme cellBackgroundColor];
    self.textLabel.backgroundColor = [UIColor clearColor];

    _titleLabel.textColor = [theme primaryTextColor];
    _subtitleLabel.textColor = [theme secondaryTextColor];
    _ipLabel.textColor = [theme secondaryTextColor];

    _titleLabel.text = node.hostname.length ? node.hostname : node.name;
    _subtitleLabel.text = [NSString stringWithFormat:@"%@ • %@", [node osDisplayName], node.user.length ? node.user : node.fqdn];
    _ipLabel.text = node.primaryIPv4.length ? node.primaryIPv4 : (node.primaryIPv6 ?: @"-");

    _osIconView.image = [theme osIconForOS:node.os isOnline:node.isOnline size:CGSizeMake(32, 32)];

    // Status pill
    NSString *statusText = [node statusDescription];
    UIColor *statusColor = node.isOnline ? [theme onlineGreenColor] : [theme offlineGreyColor];
    _statusBadgeView.image = [theme pillImageWithColor:statusColor text:statusText font:[UIFont boldSystemFontOfSize:10]];
    _statusBadgeView.hidden = NO;

    // Exit node badge
    if (node.isExitNode) {
        _exitBadgeView.image = [theme pillImageWithColor:[theme exitNodeBlueColor] text:L(@"EXIT NODE") font:[UIFont boldSystemFontOfSize:9]];
        _exitBadgeView.hidden = NO;
    } else {
        _exitBadgeView.hidden = YES;
    }

    // SSH badge
    if (node.sshEnabled) {
        _sshBadgeView.image = [theme pillImageWithColor:[theme sshPurpleColor] text:L(@"SSH") font:[UIFont boldSystemFontOfSize:9]];
        _sshBadgeView.hidden = NO;
    } else {
        _sshBadgeView.hidden = YES;
    }

    [self setNeedsLayout];
}

- (void)layoutSubviews
{
    [super layoutSubviews];
    CGFloat contentW = self.contentView.bounds.size.width;
    CGFloat contentH = self.contentView.bounds.size.height;

    _osIconView.frame = CGRectMake(10, (contentH - 32) / 2.0, 32, 32);

    CGFloat left = 50;
    CGFloat rightPadding = 10;
    CGFloat badgeX = contentW - rightPadding;

    // Layout badges right-to-left
    if (!_statusBadgeView.hidden && _statusBadgeView.image) {
        CGSize s = _statusBadgeView.image.size;
        badgeX -= s.width;
        _statusBadgeView.frame = CGRectMake(badgeX, 8, s.width, s.height);
        badgeX -= 4;
    }
    if (!_exitBadgeView.hidden && _exitBadgeView.image) {
        CGSize s = _exitBadgeView.image.size;
        badgeX -= s.width;
        _exitBadgeView.frame = CGRectMake(badgeX, 8, s.width, s.height);
        badgeX -= 4;
    }
    if (!_sshBadgeView.hidden && _sshBadgeView.image) {
        CGSize s = _sshBadgeView.image.size;
        badgeX -= s.width;
        _sshBadgeView.frame = CGRectMake(badgeX, 8, s.width, s.height);
        badgeX -= 4;
    }

    CGFloat availableTitleW = badgeX - left - 4;
    _titleLabel.frame = CGRectMake(left, 7, availableTitleW > 50 ? availableTitleW : 120, 18);
    _ipLabel.frame = CGRectMake(left, 27, contentW - left - 10, 16);
    _subtitleLabel.frame = CGRectMake(left, 43, contentW - left - 10, 16);
}

@end
