#import "STWidgets.h"
@interface STGameController : UITableViewController
@property(nonatomic, strong) NSDictionary *game;
@end
@interface STReviewController : UITableViewController
@property(nonatomic, copy) NSString *appid;
@end
@interface STGameListController : UITableViewController
@property(nonatomic, strong) NSArray *games;
@property(nonatomic, copy) NSString *mode;
@property(nonatomic, copy) NSString *steamid;
@end
@interface STProfileScreen : UITableViewController
@property(nonatomic, copy) NSString *identifier;
@end
@interface STFriendsController : UITableViewController
@end
@interface STListController : UITableViewController
@property(nonatomic, copy) NSString *mode;
@property(nonatomic, copy) NSString *steamid;
@property(nonatomic, strong) NSDictionary *game;
@end
@interface STChatController : UIViewController
@property(nonatomic, copy) NSString *friendID;
@property(nonatomic, copy) NSString *groupID;
@property(nonatomic, copy) NSString *roomID;
@end
@interface STCartController : UITableViewController
@end
@interface STFilterController : UITableViewController
@property(nonatomic, copy) void (^changed)(NSDictionary *filters);
@property(nonatomic, strong) NSMutableDictionary *filters;
@end
@interface STCollectionsController : UITableViewController
@property(nonatomic, strong) NSArray *games;
@property(nonatomic, copy) NSString *assignAppID;
@end
@interface STMoreController : UITableViewController
@end
