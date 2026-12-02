#import <UIKit/UIKit.h>
#import "TRTorrent.h"

@interface TRTorrentCell : UITableViewCell

@property (nonatomic, strong) TRTorrent *torrent;

+ (CGFloat)rowHeight;

@end
