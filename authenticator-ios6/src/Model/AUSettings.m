#import "AUSettings.h"
#import "AUCommon.h"

static NSString *const kPrefTimeOffset = @"AUTimeOffset";
static NSString *const kPrefHideCodes = @"AUHideCodesByDefault";
static NSString *const kPrefTapToCopy = @"AUTapToCopy";
static NSString *const kPrefSoundEffects = @"AUSoundEffectsEnabled";
static NSString *const kPrefDarkTheme = @"AUDarkTheme";

@implementation AUSettings

+ (instancetype)sharedSettings {
    static AUSettings *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[AUSettings alloc] init];
    });
    return instance;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        NSUserDefaults *defs = [NSUserDefaults standardUserDefaults];
        self.timeOffset = [defs integerForKey:kPrefTimeOffset];
        self.hideCodesByDefault = [defs boolForKey:kPrefHideCodes];
        
        if ([defs objectForKey:kPrefTapToCopy] != nil) {
            self.tapToCopy = [defs boolForKey:kPrefTapToCopy];
        } else {
            self.tapToCopy = YES;
        }
        
        if ([defs objectForKey:kPrefSoundEffects] != nil) {
            self.soundEffectsEnabled = [defs boolForKey:kPrefSoundEffects];
        } else {
            self.soundEffectsEnabled = YES;
        }
        
        self.darkTheme = [defs boolForKey:kPrefDarkTheme];
    }
    return self;
}

- (void)save {
    NSUserDefaults *defs = [NSUserDefaults standardUserDefaults];
    [defs setInteger:self.timeOffset forKey:kPrefTimeOffset];
    [defs setBool:self.hideCodesByDefault forKey:kPrefHideCodes];
    [defs setBool:self.tapToCopy forKey:kPrefTapToCopy];
    [defs setBool:self.soundEffectsEnabled forKey:kPrefSoundEffects];
    [defs setBool:self.darkTheme forKey:kPrefDarkTheme];
    [defs synchronize];
    [[NSNotificationCenter defaultCenter] postNotificationName:AUThemeDidChangeNotification object:self];
}

- (void)reset {
    self.timeOffset = 0;
    self.hideCodesByDefault = NO;
    self.tapToCopy = YES;
    self.soundEffectsEnabled = YES;
    self.darkTheme = NO;
    [self save];
}

@end
