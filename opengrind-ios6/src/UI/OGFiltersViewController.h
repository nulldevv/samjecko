#import <UIKit/UIKit.h>
#import "OGModels.h"

@interface OGFiltersViewController : UITableViewController

@property (nonatomic, strong) OGGridFilters *filters;
@property (nonatomic, copy) void (^onApply)(OGGridFilters *updatedFilters);

@end
