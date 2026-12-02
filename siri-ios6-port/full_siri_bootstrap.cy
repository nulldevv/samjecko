var sub = dlopen("/usr/lib/libsubstrate.dylib", 9);
var hookFn = dlsym(sub, "MSHookFunction");
var MSHookFunction = new Functor(hookFn, "v^v^v^^v");

var mgDylib = dlopen("/usr/lib/libMobileGestalt.dylib", 2);
var real_mgCopy = dlsym(mgDylib, "MGCopyAnswer");

var orig_MGCopyAnswer = new (typedef void *);

var hook_MGCopyAnswer = new Functor(function(prop) {
    if (prop) {
        var str = [prop description];
        if ([str isEqualToString:@"assistant"] || [str isEqualToString:@"dictation"]) {
            return kCFBooleanTrue;
        }
    }
    var orig = new Functor(*orig_MGCopyAnswer, "@@");
    return orig(prop);
}, "@@");

MSHookFunction(real_mgCopy, hook_MGCopyAnswer, orig_MGCopyAnswer);

// 2. Add NSBundle methods
var cls = objc_getClass("NSBundle");
var sel = @selector(assistantUILocalizedStringForKey:table:);
var imp = new Functor(function(self, _cmd, key, table) {
    return [self localizedStringForKey:key value:key table:table];
}, "@@:@@");
class_addMethod(cls, sel, imp, "@@:@@");

var sel2 = @selector(assistantUIBundle);
var imp2 = new Functor(function(self, _cmd) {
    return [NSBundle bundleWithPath:@"/System/Library/PrivateFrameworks/AssistantUI.framework"];
}, "@@:");
class_addMethod(cls, sel2, imp2, "@@:");

// 3. Load plugin in SBAssistantController
var ac = [objc_getClass("SBAssistantController") sharedInstance];
var loaded = [ac _loadPlugin];
var supp = [ac pluginSupportedAndEnabled];
var pc = [ac pluginController];

var out = "Plugin loaded: " + loaded + "\n";
out += "ac pluginSupportedAndEnabled: " + supp + "\n";
out += "pc: " + pc + "\n";
if (pc) {
    out += "pc supportedAndEnabled: " + [pc supportedAndEnabled] + "\n";
}

// 4. Test trigger
var pm = [objc_getClass("SBUIPluginManager") sharedInstance];
var res = [pm handleActivationEvent:1];
out += "handleActivationEvent 1: " + res + "\n";

[out writeToFile:@"/tmp/full_bootstrap_res.txt" atomically:YES encoding:4 error:nil];
