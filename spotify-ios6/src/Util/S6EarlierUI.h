#import <UIKit/UIKit.h>
void S6RegisterCell(UITableView *table, Class cls, NSString *identifier);
UITableViewCell *S6DequeueCell(UITableView *table, NSString *identifier);
void S6MinimumScale(UILabel *label, CGFloat factor);
UIControl *S6InstallRefresh(UITableViewController *controller, UIColor *color, id target, SEL action);
BOOL S6RefreshRefreshing(UIControl *control);
void S6EndRefresh(UIControl *control);
void S6StylePlaceholder(UISearchBar *bar, UIColor *color);
void S6ExcludeFromBackup(NSString *path);

#import <MediaPlayer/MediaPlayer.h>
UIImage *S6StretchImage(UIImage *image, UIEdgeInsets insets);
void S6StyleVolume(MPVolumeView *view, UIImage *minimum, UIImage *maximum, UIImage *thumb);
