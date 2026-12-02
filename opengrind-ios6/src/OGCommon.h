#import "TNCommon.h"
#import "OGLegacyCollections.h"

#define OGLog(fmt, ...) NSLog((@"[OGrind] " fmt), ##__VA_ARGS__)
#define OGIsPad() TNIsPad()
#define OGMain(block) TNMain(block)
#define OGMakeError TNMakeError

#define OGStr(v) TNStr(v)
#define OGDict(v) TNDict(v)
#define OGArr(v) TNArr(v)
#define OGInt(v) TNInt(v)
#define OGDbl(v) TNDbl(v)
#define OGBool(v) TNBool(v)
#define OGDateFromISO(s) TNDateFromISO(s)

extern NSString * const OGAuthDidChangeNotification;
extern NSString * const OGThemeDidChangeNotification;
extern NSString * const OGLocationDidChangeNotification;
extern NSString * const OGWebSocketStateNotification;
extern NSString * const OGWebSocketEventNotification;
extern NSString * const OGInboxNeedsRefreshNotification;
extern NSString * const OGProfileUpdatedNotification;
