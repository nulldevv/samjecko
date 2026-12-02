#import <UIKit/UIKit.h>
#import "OGModels.h"

@interface OGChatViewController : UIViewController

@property (nonatomic, copy) NSString *conversationId;
@property (nonatomic) long long peerProfileId;
@property (nonatomic, copy) NSString *peerName;
@property (nonatomic, strong) OGProfile *peerProfile;

+ (NSString *)directConversationIdForPeerId:(long long)peerId;

@end
