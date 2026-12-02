#import <UIKit/UIKit.h>
void TNRegisterCell(UITableView *table, Class cls, NSString *identifier);
UITableViewCell *TNDequeueCell(UITableView *table, NSString *identifier);
void TNMinimumScale(UILabel *label, CGFloat factor);
UIControl *TNInstallRefresh(UITableViewController *controller, UIColor *color, id target, SEL action);
BOOL TNRefreshRefreshing(UIControl *control);
void TNEndRefresh(UIControl *control);
void TNStylePlaceholder(UISearchBar *bar, UIColor *color);
void TNExcludeFromBackup(NSString *path);

#import <MediaPlayer/MediaPlayer.h>
UIImage *TNStretchImage(UIImage *image, UIEdgeInsets insets);
void TNStyleVolume(MPVolumeView *view, UIImage *minimum, UIImage *maximum, UIImage *thumb);
