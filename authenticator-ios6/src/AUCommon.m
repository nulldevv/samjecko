#import "AUCommon.h"

NSString *const AUThemeDidChangeNotification = @"AUThemeDidChangeNotification";

void AULog(NSString *format, ...) {
#if DEBUG
    va_list args;
    va_start(args, format);
    NSString *msg = [[NSString alloc] initWithFormat:format arguments:args];
    va_end(args);
    NSLog(@"[Authenticator] %@", msg);
#endif
}
