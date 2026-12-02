#import <Foundation/Foundation.h>
#import <substrate.h>
#import "ModuleManager.h"

static void (*orig_SBApplicationDidFinishLaunching)(id, SEL, id);

static void hook_SBApplicationDidFinishLaunching(id self, SEL _cmd, id application) {
    orig_SBApplicationDidFinishLaunching(self, _cmd, application);
    
    // Initialize our modules after SpringBoard finishes launching
    NSLog(@"[IOS6ModernFeatures] SpringBoard finished launching, initializing modules...");
    [[ModuleManager sharedInstance] initialize];
    NSLog(@"[IOS6ModernFeatures] Tweak initialized successfully.");
}

%ctor {
    NSLog(@"[IOS6ModernFeatures] Tweak loading (ctor)...");
    
    // Hook SpringBoard's applicationDidFinishLaunching: to initialize after startup
    Class SpringBoardClass = NSClassFromString(@"SpringBoard");
    if (SpringBoardClass) {
        MSHookMessageEx(SpringBoardClass, @selector(applicationDidFinishLaunching:), (IMP)hook_SBApplicationDidFinishLaunching, (IMP *)&orig_SBApplicationDidFinishLaunching);
        NSLog(@"[IOS6ModernFeatures] Hooked applicationDidFinishLaunching:");
    } else {
        NSLog(@"[IOS6ModernFeatures] ERROR: SpringBoard class not found");
    }
}

%dtor {
    NSLog(@"[IOS6ModernFeatures] Tweak unloading...");
    [[ModuleManager sharedInstance] shutdown];
}