#import "ALCommon.h"
#define STNMain ALMain
#define STNLog ALLog
#define STNErrorCancelled -5
#define STNErrorCertificate -3
#define STNErrorNetwork -1
#define STNErrorTLS -2
#define STNErrorTimeout -4
#define STNErrorBadResponse -6
#define STNErrorDNS -7
#define STNErrorConnect -8
#define STNErrorConnectionLost -9
#define STNMakeError ALMakeError
static inline NSDictionary *STNDict(id x) {return [x isKindOfClass:[NSDictionary class]] ? x : nil;}
static inline NSArray *STNArr(id x) {return [x isKindOfClass:[NSArray class]] ? x : nil;}
static inline NSString *STNStr(id x) {return [x isKindOfClass:[NSString class]] ? x : ([x isKindOfClass:[NSNumber class]] ? [x stringValue] : nil);}
