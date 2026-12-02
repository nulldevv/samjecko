#import <UIKit/UIKit.h>
#import "MBManga.h"

@interface MBMangaDetailViewController : UIViewController <UITableViewDataSource, UITableViewDelegate>

@property (nonatomic, strong) MBManga *manga;

@end
