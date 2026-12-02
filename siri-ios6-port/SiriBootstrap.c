/* SiriBootstrap.c - Native MobileSubstrate tweak for iPad 2 Siri & Dictation */

typedef void *id;
typedef void *SEL;
typedef void *Class;
typedef void *Method;
typedef const void *CFTypeRef;
typedef const void *CFStringRef;
typedef const void *CFPropertyListRef;
typedef const void *CFDictionaryRef;
typedef void *CFRunLoopRef;
typedef void *CFRunLoopTimerRef;
typedef unsigned char Boolean;
typedef signed char BOOL;

#define YES ((BOOL)1)
#define NO  ((BOOL)0)
#define NULL ((void *)0)

typedef struct AudioStreamBasicDescription {
    double mSampleRate;
    unsigned int mFormatID;
    unsigned int mFormatFlags;
    unsigned int mBytesPerPacket;
    unsigned int mFramesPerPacket;
    unsigned int mBytesPerFrame;
    unsigned int mChannelsPerFrame;
    unsigned int mBitsPerChannel;
    unsigned int mReserved;
} AudioStreamBasicDescription;

typedef void *AudioConverterRef;
typedef int OSStatus;

extern int getpid(void);
extern const char *getprogname(void);
extern int strcmp(const char *s1, const char *s2);
extern int access(const char *path, int mode);
extern int unlink(const char *path);

extern id objc_getClass(const char *name);
extern SEL sel_registerName(const char *name);
extern id objc_msgSend(id self, SEL op, ...);
extern BOOL class_addMethod(Class cls, SEL name, void *imp, const char *types);
extern Method class_getInstanceMethod(Class cls, SEL name);
extern Method class_getClassMethod(Class cls, SEL name);
extern Method *class_copyMethodList(Class cls, unsigned int *outCount);
extern SEL method_getName(Method m);
extern const char *method_getTypeEncoding(Method m);
extern const char *sel_getName(SEL sel);
extern int objc_getClassList(Class *buffer, int bufferLen);
extern const char *class_getName(Class cls);
extern void free(void *ptr);
extern void *malloc(unsigned long size);
extern void *realloc(void *ptr, unsigned long size);
extern int strncmp(const char *s1, const char *s2, unsigned long n);
extern void *method_getImplementation(Method m);
extern void *method_setImplementation(Method m, void *imp);
extern void MSHookFunction(void *symbol, void *hook, void **old);
extern void *dlopen(const char *path, int mode);
extern void *dlsym(void *handle, const char *symbol);
extern Boolean CFEqual(CFTypeRef cf1, CFTypeRef cf2);
extern const void * const kCFBooleanTrue;
extern CFRunLoopRef CFRunLoopGetMain(void);
extern void CFRunLoopAddTimer(CFRunLoopRef rl, CFRunLoopTimerRef timer, CFStringRef mode);
extern CFRunLoopTimerRef CFRunLoopTimerCreate(void *allocator, double fireDate, double interval, unsigned long flags, long order, void (*callout)(CFRunLoopTimerRef, void *), void *context);
extern double CFAbsoluteTimeGetCurrent(void);

extern void *CFNotificationCenterGetLocalCenter(void);
extern void CFNotificationCenterAddObserver(void *center, const void *observer, void (*callout)(void *, void *, CFStringRef, const void *, CFDictionaryRef), CFStringRef name, const void *object, int suspensionBehavior);

extern CFStringRef __CFStringMakeConstantString(const char *cStr);
#define CFSTR(cStr) __CFStringMakeConstantString(cStr)

typedef struct __sFILE FILE;
extern FILE *fopen(const char *path, const char *mode);
extern int fprintf(FILE *stream, const char *format, ...);
extern int vfprintf(FILE *stream, const char *format, __builtin_va_list arg);
extern int fclose(FILE *stream);

static inline id nsstring(const char *s) {
    Class c = objc_getClass("NSString");
    SEL sel = sel_registerName("stringWithUTF8String:");
    return objc_msgSend(c, sel, s);
}

static inline void log_msg(const char *fmt, ...) {
    FILE *f = fopen("/tmp/siri_bootstrap.log", "a");
    if (f) {
        __builtin_va_list args;
        __builtin_va_start(args, fmt);
        vfprintf(f, fmt, args);
        __builtin_va_end(args);
        fclose(f);
    }
}

// 1. Export C symbols weakly needed by Assistant.uibundle from AssistantUI
__attribute__((visibility("default")))
id AFUIGetLanguageCode(void) {
    return nsstring("en-US");
}

__attribute__((visibility("default")))
void AFUISetLanguageCode(id code) {
}

__attribute__((visibility("default")))
void AFUIPurgeCachedLocalizedStrings(void) {
}

__attribute__((visibility("default")))
id AFUITranscriptModalityChangedNotification = (id)0;

__attribute__((visibility("default")))
id AFUITranscriptModalityKey = (id)0;

// 2. NSBundle category methods
static id assistantUILocalizedStringForKey_table(id self, SEL _cmd, id key, id table) {
    SEL locSel = sel_registerName("localizedStringForKey:value:table:");
    id val = objc_msgSend(self, locSel, key, key, table);
    if (!val || (objc_msgSend(val, sel_registerName("isEqualToString:"), key))) {
        Class bCls = objc_getClass("NSBundle");
        SEL bPathSel = sel_registerName("bundleWithPath:");
        id ab = objc_msgSend(bCls, bPathSel, nsstring("/System/Library/SpringBoardPlugins/Assistant.uibundle"));
        if (ab) {
            val = objc_msgSend(ab, locSel, key, key, table);
        }
    }
    return val ? val : key;
}

static id assistantUIBundle(id self, SEL _cmd) {
    Class bCls = objc_getClass("NSBundle");
    SEL bPathSel = sel_registerName("bundleWithPath:");
    return objc_msgSend(bCls, bPathSel, nsstring("/System/Library/SpringBoardPlugins/Assistant.uibundle"));
}

// 3. Hook real MGCopyAnswer in libMobileGestalt with recursion guard
static CFPropertyListRef (*orig_MGCopyAnswer)(CFStringRef property) = NULL;
static int in_mg = 0;

static CFPropertyListRef my_MGCopyAnswer(CFStringRef property) {
    if (!in_mg && property) {
        in_mg = 1;
        if (CFEqual(property, CFSTR("assistant")) || CFEqual(property, CFSTR("dictation"))) {
            in_mg = 0;
            return kCFBooleanTrue;
        }
        in_mg = 0;
    }
    return orig_MGCopyAnswer ? ((CFPropertyListRef (*)(CFStringRef))((unsigned long)orig_MGCopyAnswer & ~1UL))(property) : NULL;
}

// 4. Hook AssistantServices capability checks
static BOOL my_AFAssistantCapable(void) {
    return YES;
}

static BOOL my_AFDictationCapable(void) {
    return YES;
}

// 5. Hook ACAssistantController & SBAssistantController supportedAndEnabled
static BOOL my_supportedAndEnabled(id self, SEL _cmd) {
    return YES;
}

static BOOL my_pluginSupportedAndEnabled(id self, SEL _cmd) {
    return YES;
}

// 6. Hook SpringBoard _menuButtonWasHeld
static void (*orig_menuButtonWasHeld)(id self, SEL _cmd) = NULL;

static void my_menuButtonWasHeld(id self, SEL _cmd) {
    log_msg("[home] _menuButtonWasHeld triggered in SpringBoard!\n");

    Class sbaCls = objc_getClass("SBAssistantController");
    if (sbaCls) {
        id ac = objc_msgSend(sbaCls, sel_registerName("sharedInstance"));
        if (ac) {
            BOOL isVis = (BOOL)objc_msgSend(ac, sel_registerName("isVisible"));
            if (isVis) {
                log_msg("[home] Siri is already visible! Ignoring repeat menuButtonWasHeld\n");
                return;
            }
        }
    }

    Class pmCls = objc_getClass("SBUIPluginManager");
    if (pmCls) {
        id pm = objc_msgSend(pmCls, sel_registerName("sharedInstance"));
        if (pm) {
            id res = objc_msgSend(pm, sel_registerName("handleActivationEvent:"), (void *)1);
            log_msg("[home] handleActivationEvent:1 returned %p\n", res);
            if (res) return;
        }
    }

    if (orig_menuButtonWasHeld) {
        orig_menuButtonWasHeld(self, _cmd);
    }
}

// 7. Timer to monitor /tmp/trigger_siri
static void timer_callback(CFRunLoopTimerRef timer, void *info) {
    if (access("/tmp/trigger_siri", 0) == 0) {
        unlink("/tmp/trigger_siri");
        log_msg("[trigger] Found /tmp/trigger_siri! Firing handleActivationEvent:1...\n");
        Class pmCls = objc_getClass("SBUIPluginManager");
        if (pmCls) {
            id pm = objc_msgSend(pmCls, sel_registerName("sharedInstance"));
            if (pm) {
                id res = objc_msgSend(pm, sel_registerName("handleActivationEvent:"), (void *)1);
                log_msg("[trigger] handleActivationEvent:1 returned %p\n", res);
            }
        }
    }
}

// 8. setup_siri when SpringBoard finishes launch
static int setup_done = 0;
static BOOL my_langSupported(id self, SEL _cmd, id code, id *err) { return YES; }

static void setup_siri(void) {
    if (setup_done) return;
    setup_done = 1;

    log_msg("[setup] setup_siri running in SpringBoard (pid %d)!\n", getpid());

    // 0. Re-register methods in AssistantUI and Assistant.uibundle to link runtime selectors
    int numClasses = objc_getClassList(NULL, 0);
    if (numClasses > 0) {
        Class *classes = (Class *)malloc(sizeof(Class) * numClasses);
        if (classes) {
            numClasses = objc_getClassList(classes, numClasses);
            int fixed_methods = 0;
            for (int i = 0; i < numClasses; i++) {
                Class c = classes[i];
                const char *cname = class_getName(c);
                if (cname && (strncmp(cname, "AFUI", 4) == 0 || strncmp(cname, "SiriUI", 6) == 0 || strncmp(cname, "SUIC", 4) == 0 || strncmp(cname, "AC", 2) == 0)) {
                    unsigned int mcount = 0;
                    Method *methods = class_copyMethodList(c, &mcount);
                    if (methods) {
                        for (unsigned int m_idx = 0; m_idx < mcount; m_idx++) {
                            Method m_ptr = methods[m_idx];
                            SEL s = method_getName(m_ptr);
                            const char *sname = sel_getName(s);
                            const char *types = method_getTypeEncoding(m_ptr);
                            void *imp = method_getImplementation(m_ptr);
                            SEL real_s = sel_registerName(sname);
                            class_addMethod(c, real_s, imp, types);
                            fixed_methods++;
                        }
                        free(methods);
                    }
                }
            }
            free(classes);
            log_msg("[setup] Re-registered %d methods across AssistantUI/AC classes!\n", fixed_methods);
        }
    }

    // String constants
    AFUITranscriptModalityChangedNotification = nsstring("AFUITranscriptModalityChangedNotification");
    AFUITranscriptModalityKey = nsstring("AFUITranscriptModalityKey");

    // Add NSBundle methods
    Class bCls = objc_getClass("NSBundle");
    if (bCls) {
        class_addMethod(bCls, sel_registerName("assistantUILocalizedStringForKey:table:"),
                        (void *)assistantUILocalizedStringForKey_table, "@@:@@");
        class_addMethod(bCls, sel_registerName("assistantUIBundle"),
                        (void *)assistantUIBundle, "@@:");
    }

    // Hook SBAssistantController
    Class sbaCls = objc_getClass("SBAssistantController");
    if (sbaCls) {
        Method m = class_getInstanceMethod(sbaCls, sel_registerName("pluginSupportedAndEnabled"));
        if (m) {
            method_setImplementation(m, (void *)my_pluginSupportedAndEnabled);
        } else {
            class_addMethod(sbaCls, sel_registerName("pluginSupportedAndEnabled"), (void *)my_pluginSupportedAndEnabled, "c@:");
        }

        // Call _loadPlugin
        id ac = objc_msgSend(sbaCls, sel_registerName("sharedInstance"));
        if (ac) {
            objc_msgSend(ac, sel_registerName("_loadPlugin"));
            id pc = objc_msgSend(ac, sel_registerName("pluginController"));
            log_msg("[setup] Called _loadPlugin on ac=%p, pc=%p\n", ac, pc);
        }
    }

    {
        Class afc = objc_getClass("AFConnection");
        if (afc) {
            Method mm = class_getClassMethod(afc, sel_registerName("assistantIsSupportedForLanguageCode:error:"));
            if (mm) method_setImplementation(mm, (void *)my_langSupported);
        }
    }

    // Hook ACAssistantController
    Class acCls = objc_getClass("ACAssistantController");
    if (acCls) {
        Method m2 = class_getInstanceMethod(acCls, sel_registerName("supportedAndEnabled"));
        if (m2) {
            method_setImplementation(m2, (void *)my_supportedAndEnabled);
        } else {
            class_addMethod(acCls, sel_registerName("supportedAndEnabled"), (void *)my_supportedAndEnabled, "c@:");
        }
    }

    // Hook _menuButtonWasHeld
    Method mMenu = class_getInstanceMethod(objc_getClass("SpringBoard"), sel_registerName("_menuButtonWasHeld"));
    if (mMenu) {
        orig_menuButtonWasHeld = (void (*)(id, SEL))method_setImplementation(mMenu, (void *)my_menuButtonWasHeld);
        log_msg("[setup] Hooked _menuButtonWasHeld!\n");
    }

    // Add timer on main runloop
    CFRunLoopTimerRef timer = CFRunLoopTimerCreate(NULL, CFAbsoluteTimeGetCurrent() + 1.0, 1.0, 0, 0, timer_callback, NULL);
    if (timer) {
        CFRunLoopAddTimer(CFRunLoopGetMain(), timer, (CFStringRef)CFSTR("kCFRunLoopCommonModes"));
        log_msg("[setup] Added CFRunLoop timer for /tmp/trigger_siri\n");
    }
}

// Hooks for launch methods
static void (*orig_applicationDidFinishLaunching)(id self, SEL _cmd, id app) = NULL;
static void my_applicationDidFinishLaunching(id self, SEL _cmd, id app) {
    if (orig_applicationDidFinishLaunching) orig_applicationDidFinishLaunching(self, _cmd, app);
    setup_siri();
}

static BOOL (*orig_appDidLaunchWithOptions)(id self, SEL _cmd, id app, id opts) = NULL;
static BOOL my_appDidLaunchWithOptions(id self, SEL _cmd, id app, id opts) {
    BOOL ret = YES;
    if (orig_appDidLaunchWithOptions) ret = orig_appDidLaunchWithOptions(self, _cmd, app, opts);
    setup_siri();
    return ret;
}

static void notif_callback(void *center, void *observer, CFStringRef name, const void *object, CFDictionaryRef userInfo) {
    setup_siri();
}

// 9. AudioConverterNew hook for mediaserverd
static OSStatus (*orig_AudioConverterNew)(const AudioStreamBasicDescription *inSourceFormat, const AudioStreamBasicDescription *inDestinationFormat, AudioConverterRef *outAudioConverter) = NULL;

static OSStatus my_AudioConverterNew(const AudioStreamBasicDescription *inSourceFormat, const AudioStreamBasicDescription *inDestinationFormat, AudioConverterRef *outAudioConverter) {
    OSStatus res = orig_AudioConverterNew ? orig_AudioConverterNew(inSourceFormat, inDestinationFormat, outAudioConverter) : -50;
    FILE *f = fopen("/tmp/siri_bootstrap.log", "a");
    if (f) {
        fprintf(f, "[AudioConverterNew] res=%d\n", (int)res);
        if (inSourceFormat) {
            fprintf(f, "  src: rate=%.1f fmt=%.4s flags=0x%x bytesPerPkt=%u framesPerPkt=%u bytesPerFrame=%u channels=%u bitsPerChan=%u\n",
                inSourceFormat->mSampleRate, (char*)&inSourceFormat->mFormatID, inSourceFormat->mFormatFlags,
                inSourceFormat->mBytesPerPacket, inSourceFormat->mFramesPerPacket, inSourceFormat->mBytesPerFrame,
                inSourceFormat->mChannelsPerFrame, inSourceFormat->mBitsPerChannel);
        }
        if (inDestinationFormat) {
            fprintf(f, "  dst: rate=%.1f fmt=%.4s flags=0x%x bytesPerPkt=%u framesPerPkt=%u bytesPerFrame=%u channels=%u bitsPerChan=%u\n",
                inDestinationFormat->mSampleRate, (char*)&inDestinationFormat->mFormatID, inDestinationFormat->mFormatFlags,
                inDestinationFormat->mBytesPerPacket, inDestinationFormat->mFramesPerPacket, inDestinationFormat->mBytesPerFrame,
                inDestinationFormat->mChannelsPerFrame, inDestinationFormat->mBitsPerChannel);
        }
        fclose(f);
    }
    return res;
}

// 10. ADSpeechManager hooks for assistantd
static void (*orig_vcDidStart)(id self, SEL _cmd, id vc, BOOL success) = NULL;
static void my_vcDidStart(id self, SEL _cmd, id vc, BOOL success) {
    log_msg("[speech] vcDidStartRecording success=%d\n", (int)success);
    if (orig_vcDidStart) orig_vcDidStart(self, _cmd, vc, success);
}

static void (*orig_vcDidStop)(id self, SEL _cmd, id vc, int reason) = NULL;
static void my_vcDidStop(id self, SEL _cmd, id vc, int reason) {
    log_msg("[speech] vcDidStopRecording reason=%d (0x%x) caller=%p\n", reason, (unsigned int)reason, __builtin_return_address(0));
    if (orig_vcDidStop) orig_vcDidStop(self, _cmd, vc, reason);
}

static void (*orig_recStoppedErr)(id self, SEL _cmd, id err, BOOL alert, int mode) = NULL;
static void my_recStoppedErr(id self, SEL _cmd, id err, BOOL alert, int mode) {
    SEL descSel = sel_registerName("description");
    id desc = err ? objc_msgSend(err, descSel) : NULL;
    SEL utf8Sel = sel_registerName("UTF8String");
    const char *errStr = desc ? (const char *)objc_msgSend(desc, utf8Sel) : "nil";
    log_msg("[speech] recStoppedWithError: %s alert=%d mode=%d caller=%p\n", errStr, (int)alert, mode, __builtin_return_address(0));
    if (orig_recStoppedErr) orig_recStoppedErr(self, _cmd, err, alert, mode);
}

static void (*orig_codecErr)(id self, SEL _cmd, id vc, BOOL encode, BOOL decode, id err) = NULL;
static void my_codecErr(id self, SEL _cmd, id vc, BOOL encode, BOOL decode, id err) {
    SEL descSel = sel_registerName("description");
    id desc = err ? objc_msgSend(err, descSel) : NULL;
    SEL utf8Sel = sel_registerName("UTF8String");
    const char *errStr = desc ? (const char *)objc_msgSend(desc, utf8Sel) : "nil";
    log_msg("[speech] codecError encode=%d decode=%d err=%s\n", (int)encode, (int)decode, errStr);
    if (orig_codecErr) orig_codecErr(self, _cmd, vc, encode, decode, err);
}

typedef struct Dl_info {
    const char *dli_fname;
    void *dli_fbase;
    const char *dli_sname;
    void *dli_saddr;
} Dl_info;
extern int dladdr(const void *, Dl_info *);

static void (*orig_cancelSpeech)(id self, SEL _cmd, BOOL alert) = NULL;
static void my_cancelSpeech(id self, SEL _cmd, BOOL alert) {
    Dl_info info;
    const char *sname = "unknown";
    const char *fname = "unknown";
    if (dladdr(__builtin_return_address(0), &info)) {
        if (info.dli_sname) sname = info.dli_sname;
        if (info.dli_fname) fname = info.dli_fname;
    }
    log_msg("[speech] cancelSpeechCaptureSuppressingAlert:%d caller=%p (%s in %s)\n", (int)alert, __builtin_return_address(0), sname, fname);
    if (orig_cancelSpeech) orig_cancelSpeech(self, _cmd, alert);
}

static void (*orig_stopSpeech)(id self, SEL _cmd, int event, id devId) = NULL;
static void my_stopSpeech(id self, SEL _cmd, int event, id devId) {
    log_msg("[speech] stopSpeechCaptureForEvent:%d devId=%p caller=%p\n", event, devId, __builtin_return_address(0));
    if (orig_stopSpeech) orig_stopSpeech(self, _cmd, event, devId);
}

static void (*orig_smDidFail)(id self, SEL _cmd, id sm, id err) = NULL;
static void my_smDidFail(id self, SEL _cmd, id sm, id err) {
    SEL descSel = sel_registerName("description");
    id desc = err ? objc_msgSend(err, descSel) : NULL;
    SEL utf8Sel = sel_registerName("UTF8String");
    const char *errStr = desc ? (const char *)objc_msgSend(desc, utf8Sel) : "nil";
    log_msg("[commandCenter] speechManager:didFailWithError: %s caller=%p\n", errStr, __builtin_return_address(0));
    if (orig_smDidFail) orig_smDidFail(self, _cmd, sm, err);
}

static BOOL my_dictationIsEnabled(id self, SEL _cmd) {
    return YES;
}

static BOOL my_assistantIsEnabled(id self, SEL _cmd) {
    return YES;
}

__attribute__((constructor))
static void siri_bootstrap_init(void) {
    const char *pname = getprogname();
    if (!pname) pname = "unknown";
    log_msg("[init] SiriBootstrap in %s (pid %d)\n", pname, getpid());

    // Hook MGCopyAnswer in libMobileGestalt
    void *mg = dlopen("/usr/lib/libMobileGestalt.dylib", 2);
    if (mg) {
        void *mgSym = dlsym(mg, "MGCopyAnswer");
        if (mgSym) {
            MSHookFunction(mgSym, (void *)my_MGCopyAnswer, (void **)&orig_MGCopyAnswer);
            log_msg("[init] Hooked MGCopyAnswer in %s\n", pname);
        }
    }

    // Hook AFPreferences
    Class afpCls = objc_getClass("AFPreferences");
    if (afpCls) {
        Method mDict = class_getInstanceMethod(afpCls, sel_registerName("dictationIsEnabled"));
        if (mDict) method_setImplementation(mDict, (void *)my_dictationIsEnabled);
        Method mAsst = class_getInstanceMethod(afpCls, sel_registerName("assistantIsEnabled"));
        if (mAsst) method_setImplementation(mAsst, (void *)my_assistantIsEnabled);
        log_msg("[init] Hooked AFPreferences in %s\n", pname);
    }

    void *asLib = dlopen("/System/Library/PrivateFrameworks/AssistantServices.framework/AssistantServices", 2);
    if (asLib) {
        void *asstCap = dlsym(asLib, "AFAssistantCapable");
        if (asstCap) {
            void *old = NULL;
            MSHookFunction(asstCap, (void *)my_AFAssistantCapable, &old);
        }
        void *dictCap = dlsym(asLib, "AFDictationCapable");
        if (dictCap) {
            void *old = NULL;
            MSHookFunction(dictCap, (void *)my_AFDictationCapable, &old);
        }
        log_msg("[init] Hooked AssistantServices capability checks in %s\n", pname);
    }

    // mediaserverd hooks
    if (strcmp(pname, "mediaserverd") == 0) {
        void *acSym = dlsym((void *)-2, "AudioConverterNew");
        if (acSym) {
            MSHookFunction(acSym, (void *)my_AudioConverterNew, (void **)&orig_AudioConverterNew);
            log_msg("[init] Hooked AudioConverterNew in mediaserverd\n");
        }
    }

    // assistantd hooks
    if (strcmp(pname, "assistantd") == 0) {
        Class smCls = objc_getClass("ADSpeechManager");
        if (smCls) {
            Method mStart = class_getInstanceMethod(smCls, sel_registerName("voiceControllerDidStartRecording:successfully:"));
            if (mStart) {
                orig_vcDidStart = (void (*)(id, SEL, id, BOOL))method_setImplementation(mStart, (void *)my_vcDidStart);
            }
            Method mStop = class_getInstanceMethod(smCls, sel_registerName("voiceControllerDidStopRecording:forReason:"));
            if (mStop) {
                orig_vcDidStop = (void (*)(id, SEL, id, int))method_setImplementation(mStop, (void *)my_vcDidStop);
            }
            Method mErr = class_getInstanceMethod(smCls, sel_registerName("_recordingStoppedWithError:shouldPlayAlert:endpointMode:"));
            if (mErr) {
                orig_recStoppedErr = (void (*)(id, SEL, id, BOOL, int))method_setImplementation(mErr, (void *)my_recStoppedErr);
            }
            Method mCodec = class_getInstanceMethod(smCls, sel_registerName("voiceControllerCodecErrorDidOccur:wasEncode:wasDecode:error:"));
            if (mCodec) {
                orig_codecErr = (void (*)(id, SEL, id, BOOL, BOOL, id))method_setImplementation(mCodec, (void *)my_codecErr);
            }
            Method mCancel = class_getInstanceMethod(smCls, sel_registerName("cancelSpeechCaptureSuppressingAlert:"));
            if (mCancel) {
                orig_cancelSpeech = (void (*)(id, SEL, BOOL))method_setImplementation(mCancel, (void *)my_cancelSpeech);
            }
            Method mStopSpeech = class_getInstanceMethod(smCls, sel_registerName("stopSpeechCaptureForEvent:deviceIdentifier:"));
            if (mStopSpeech) {
                orig_stopSpeech = (void (*)(id, SEL, int, id))method_setImplementation(mStopSpeech, (void *)my_stopSpeech);
            }
            Class ccCls = objc_getClass("ADCommandCenter");
            if (ccCls) {
                Method mFail = class_getInstanceMethod(ccCls, sel_registerName("speechManager:didFailWithError:"));
                if (mFail) {
                    orig_smDidFail = (void (*)(id, SEL, id, id))method_setImplementation(mFail, (void *)my_smDidFail);
                }
            }
            log_msg("[init] Hooked ADSpeechManager & ADCommandCenter methods in assistantd\n");
        }
    }

    // Hook launch methods in SpringBoard
    Class sbCls = objc_getClass("SpringBoard");
    if (sbCls) {
        Method mLaunch = class_getInstanceMethod(sbCls, sel_registerName("applicationDidFinishLaunching:"));
        if (mLaunch) {
            orig_applicationDidFinishLaunching = (void (*)(id, SEL, id))method_setImplementation(mLaunch, (void *)my_applicationDidFinishLaunching);
        }
        Method mOpts = class_getInstanceMethod(sbCls, sel_registerName("application:didFinishLaunchingWithOptions:"));
        if (mOpts) {
            orig_appDidLaunchWithOptions = (BOOL (*)(id, SEL, id, id))method_setImplementation(mOpts, (void *)my_appDidLaunchWithOptions);
        }

        void *center = CFNotificationCenterGetLocalCenter();
        if (center) {
            CFNotificationCenterAddObserver(center, NULL, notif_callback, CFSTR("UIApplicationDidFinishLaunchingNotification"), NULL, 0);
            log_msg("[init] Registered UIApplicationDidFinishLaunchingNotification observer\n");
        }
    }
}
