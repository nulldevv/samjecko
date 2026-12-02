#import <UIKit/UIKit.h>
#import "MBManga.h"

@interface MBReaderViewController : UIViewController <UIScrollViewDelegate>

@property (nonatomic, strong) MBManga *manga;
@property (nonatomic, strong) MBChapter *chapter;
@property (nonatomic, assign) NSInteger chapterNumber;

@end
