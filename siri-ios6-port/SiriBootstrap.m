#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <substrate.h>

// 1. Weak C functions from AssistantUI
__attribute__((visibility("default")))
NSString *AFUIGetLanguageCode(void) {
    return @"en-US";
}

__attribute__((visibility("default")))
void AFUISetLanguageCode(NSString *code) {
}

__attribute__((visibility("default")))
void AFUIPurgeCachedLocalizedStrings(void) {
}

__attribute__((visibility("default")))
NSString * const AFUITranscriptModalityChangedNotification = @"AFUITranscriptModalityChangedNotification";

__attribute__((visibility("default")))
NSString * const AFUITranscriptModalityKey = @"AFUITranscriptModalityKey";

// 2. NSBundle category for AssistantUI
@implementation NSBundle (AssistantUI)
- (NSString *)assistantUILocalizedStringForKey:(NSString *)key table:(NSString *)table {
    NSString *val = [self localizedStringForKey:key value:key table:table];
    if (!val || [val isEqualToString:key]) {
        NSBundle *ab = [NSBundle bundleWithPath:@"/System/Library/SpringBoardPlugins/Assistant.uibundle"];
        val = [ab localizedStringForKey:key value:key table:table];
    }
    return val ?: key;
}

- (NSBundle *)assistantUIBundle {
    return [NSBundle bundleWithPath:@"/System/Library/SpringBoardPlugins/Assistant.uibundle"];
}
@end

// 3. MobileGestalt hook
static CFPropertyListRef (*orig_MGCopyAnswer)(CFStringRef property);
static CFPropertyListRef my_MGCopyAnswer(CFStringRef property) {
    if (property) {
        if (CFEqual(property, CFSTR("assistant")) || CFEqual(property, CFSTR("dictation"))) {
            return kCFBooleanTrue;
        }
    }
    return orig_MGCopyAnswer ? orig_MGCopyAnswer(property) : NULL;
}

// 4. AssistantServices capability hooks
static BOOL (*orig_AFAssistantCapable)(void);
static BOOL my_AFAssistantCapable(void) {
    return YES;
}

static BOOL (*orig_AFDictationCapable)(void);
static BOOL my_AFDictationCapable(void) {
    return YES;
}

// 5. Constructor
__attribute__((constructor))
static void siri_bootstrap_init(void) {
    // Hook real MGCopyAnswer in libMobileGestalt
    void *mgLib = dlopen("/usr/lib/libMobileGestalt.dylib", RTLD_GLOBAL | RTLD_LAZY);
    if (mgLib) {
        void *mgSym = dlsym(mgLib, "MGCopyAnswer");
        if (mgSym) {
            MSHookFunction(mgSym, (void *)my_MGCopyAnswer, (void **)&orig_MGCopyAnswer);
        }
    }

    // Hook AssistantServices capability functions
    void *asLib = dlopen("/System/Library/PrivateFrameworks/AssistantServices.framework/AssistantServices", RTLD_GLOBAL | RTLD_LAZY);
    if (asLib) {
        void *fnAsst = dlsym(asLib, "AFAssistantCapable");
        if (fnAsst) {
            MSHookFunction(fnAsst, (void *)my_AFAssistantCapable, (void **)&orig_AFAssistantCapable);
        }
        void *fnDict = dlsym(asLib, "AFDictationCapable");
        if (fnDict) {
            MSHookFunction(fnDict, (void *)my_AFDictationCapable, (void **)&orig_AFDictationCapable);
        }
    }
}
