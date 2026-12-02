#import "TRTorrentCell.h"
#import "TRTheme.h"
#import "TRCommon.h"

@interface TRProgressBarView : UIView
@property (nonatomic, assign) double progress;
@end

@implementation TRProgressBarView
- (instancetype)initWithFrame:(CGRect)frame
{
    self = [super initWithFrame:frame];
    if (self) {
        self.backgroundColor = [UIColor clearColor];
        self.opaque = NO;
    }
    return self;
}
- (void)setProgress:(double)progress
{
    _progress = progress;
    [self setNeedsDisplay];
}
- (void)drawRect:(CGRect)rect
{
    [[TRTheme shared] drawGlossyProgressBarInRect:rect progress:_progress animatedStripes:YES];
}
@end

@interface TRTorrentCell () {
    UILabel *_titleLabel;
    UIImageView *_statusBadgeView;
    TRProgressBarView *_progressBar;
    UILabel *_statsLabel;
    UILabel *_speedLabel;
}
@end

@implementation TRTorrentCell

+ (CGFloat)rowHeight
{
    return 74.0;
}

- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuseIdentifier
{
    self = [super initWithStyle:style reuseIdentifier:reuseIdentifier];
    if (self) {
        self.accessoryType = UITableViewCellAccessoryDisclosureIndicator;

        _titleLabel = [[UILabel alloc] init];
        _titleLabel.font = [UIFont boldSystemFontOfSize:15];
        _titleLabel.backgroundColor = [UIColor clearColor];

        _statusBadgeView = [[UIImageView alloc] init];

        _progressBar = [[TRProgressBarView alloc] init];

        _statsLabel = [[UILabel alloc] init];
        _statsLabel.font = [UIFont systemFontOfSize:12];
        _statsLabel.backgroundColor = [UIColor clearColor];

        _speedLabel = [[UILabel alloc] init];
        _speedLabel.font = [UIFont boldSystemFontOfSize:11];
        _speedLabel.textAlignment = UITextAlignmentRight;
        _speedLabel.backgroundColor = [UIColor clearColor];

        [self.contentView addSubview:_titleLabel];
        [self.contentView addSubview:_statusBadgeView];
        [self.contentView addSubview:_progressBar];
        [self.contentView addSubview:_statsLabel];
        [self.contentView addSubview:_speedLabel];

        [self applyTheme];
        [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(applyTheme) name:TRThemeDidChangeNotification object:nil];
    }
    return self;
}

- (void)dealloc
{
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)applyTheme
{
    TRTheme *th = [TRTheme shared];
    self.backgroundColor = [th cellBackgroundColor];
    self.contentView.backgroundColor = [th cellBackgroundColor];
    _titleLabel.textColor = [th primaryTextColor];
    _statsLabel.textColor = [th secondaryTextColor];
    _speedLabel.textColor = [th accentColor];
}

- (void)setTorrent:(TRTorrent *)torrent
{
    _torrent = torrent;

    _titleLabel.text = torrent.name ?: L(@"Untitled");

    // Status pill
    UIColor *statusColor = [[TRTheme shared] pausedGreyColor];
    switch (torrent.state) {
        case TRTorrentStateDownloading: statusColor = [[TRTheme shared] downloadingBlueColor]; break;
        case TRTorrentStateSeeding: statusColor = [[TRTheme shared] seedingGreenColor]; break;
        case TRTorrentStateChecking: statusColor = [[TRTheme shared] checkingOrangeColor]; break;
        case TRTorrentStateCompleted: statusColor = [[TRTheme shared] emeraldColor]; break;
        case TRTorrentStateError: statusColor = [[TRTheme shared] errorRedColor]; break;
        default: break;
    }
    _statusBadgeView.image = [[TRTheme shared] pillImageWithColor:statusColor text:torrent.statusString font:[UIFont boldSystemFontOfSize:10]];

    _progressBar.progress = torrent.progress;

    int pct = (int)(torrent.progress * 100);
    NSString *sizeStr = TRFormatBytes(torrent.totalSize);
    NSString *dlStr = TRFormatBytes(torrent.downloadedBytes);

    if (torrent.state == TRTorrentStateDownloading && torrent.downloadSpeed > 0) {
        NSString *etaStr = TRFormatETA(torrent.eta);
        _statsLabel.text = [NSString stringWithFormat:@"%d%% of %@ • ETA %@", pct, sizeStr, etaStr];
        _speedLabel.text = [NSString stringWithFormat:@"↓ %@", TRFormatSpeed(torrent.downloadSpeed)];
    } else if (torrent.state == TRTorrentStateSeeding) {
        _statsLabel.text = [NSString stringWithFormat:@"100%% • Ratio %@", TRFormatRatio(torrent.ratio)];
        _speedLabel.text = [NSString stringWithFormat:@"↑ %@", TRFormatSpeed(torrent.uploadSpeed)];
    } else {
        _statsLabel.text = [NSString stringWithFormat:@"%d%% of %@ (%@)", pct, sizeStr, dlStr];
        _speedLabel.text = @"";
    }

    [self setNeedsLayout];
}

- (void)layoutSubviews
{
    [super layoutSubviews];
    CGFloat w = self.contentView.bounds.size.width;

    CGSize badgeSize = _statusBadgeView.image ? _statusBadgeView.image.size : CGSizeZero;
    CGFloat rightMargin = 10.0;
    _statusBadgeView.frame = CGRectMake(w - badgeSize.width - rightMargin, 10, badgeSize.width, badgeSize.height);

    CGFloat titleW = w - badgeSize.width - 30.0;
    _titleLabel.frame = CGRectMake(12, 10, titleW, 19);

    _progressBar.frame = CGRectMake(12, 34, w - 24, 11);

    CGFloat halfW = (w - 24) / 2.0;
    _statsLabel.frame = CGRectMake(12, 49, halfW + 40, 16);
    _speedLabel.frame = CGRectMake(w - halfW - rightMargin, 49, halfW, 16);
}

@end
