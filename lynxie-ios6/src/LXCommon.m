#import "LXCommon.h"

NSString * const LXSettingsDidChangeNotification     = @"LXSettingsDidChangeNotification";
NSString * const LXBookmarksDidChangeNotification    = @"LXBookmarksDidChangeNotification";
NSString * const LXHistoryDidChangeNotification      = @"LXHistoryDidChangeNotification";
NSString * const LXOfflinePagesDidChangeNotification = @"LXOfflinePagesDidChangeNotification";

NSString *LXFormatBytes(NSUInteger bytes)
{
    if (bytes < 1024) {
        return [NSString stringWithFormat:@"%lu B", (unsigned long)bytes];
    } else if (bytes < 1024 * 1024) {
        return [NSString stringWithFormat:@"%.1f KB", bytes / 1024.0];
    } else {
        return [NSString stringWithFormat:@"%.2f MB", bytes / (1024.0 * 1024.0)];
    }
}

NSString *LXFormatDuration(NSTimeInterval seconds)
{
    if (seconds < 1.0) {
        return [NSString stringWithFormat:@"%d ms", (int)(seconds * 1000.0)];
    } else {
        return [NSString stringWithFormat:@"%.2f s", seconds];
    }
}

NSString *LXDocumentsDirectory(void)
{
    NSArray *paths = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES);
    return [paths firstObject];
}

NSString *LXOfflineDirectory(void)
{
    NSString *dir = [LXDocumentsDirectory() stringByAppendingPathComponent:@"Offline"];
    [[NSFileManager defaultManager] createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:NULL];
    return dir;
}
