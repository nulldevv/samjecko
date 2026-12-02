#import <Foundation/Foundation.h>

@interface AUSettings : NSObject

+ (instancetype)sharedSettings;

@property (nonatomic, assign) NSInteger timeOffset; // seconds (+ or -)
@property (nonatomic, assign) BOOL hideCodesByDefault;
@property (nonatomic, assign) BOOL tapToCopy;
@property (nonatomic, assign) BOOL soundEffectsEnabled;
@property (nonatomic, assign) BOOL darkTheme;

- (void)save;
- (void)reset;

@end
