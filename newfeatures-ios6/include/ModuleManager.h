#import <Foundation/Foundation.h>

@protocol Module <NSObject>
- (NSString *)identifier;
- (NSString *)displayName;
- (BOOL)isEnabled;
- (void)setEnabled:(BOOL)enabled;
- (BOOL)isSupportedOnDevice;
- (void)activate;
- (void)deactivate;
@end

@interface ModuleManager : NSObject

+ (instancetype)sharedInstance;

- (void)initialize;
- (void)shutdown;
- (void)registerModule:(id<Module>)module;
- (void)unregisterModule:(id<Module>)module;
- (id<Module>)moduleForIdentifier:(NSString *)identifier;
- (NSArray *)allModules;
- (NSArray *)enabledModules;

@end