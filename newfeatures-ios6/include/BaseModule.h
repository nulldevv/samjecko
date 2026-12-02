#import "ModuleManager.h"

extern NSString *const kPrefsPath;

@interface BaseModule : NSObject <Module>
@property (nonatomic, copy, readonly) NSString *identifier;
@property (nonatomic, copy, readonly) NSString *displayName;
@property (nonatomic, assign) BOOL enabled;
- (instancetype)initWithIdentifier:(NSString *)identifier displayName:(NSString *)displayName;
@end