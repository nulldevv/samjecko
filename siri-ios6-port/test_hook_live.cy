var sub = dlopen("/usr/lib/libsubstrate.dylib", 9);
var hookFn = dlsym(sub, "MSHookFunction");
var MSHookFunction = new Functor(hookFn, "v^v^v^^v");

var orig_MGCopyAnswer = new (typedef void *);
var mgCopy = dlsym(RTLD_DEFAULT, "MGCopyAnswer");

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

MSHookFunction(mgCopy, hook_MGCopyAnswer, orig_MGCopyAnswer);

// Now test!
var out = "Hooked MGCopyAnswer!\n";
var mgFn = new Functor(mgCopy, "@@");
out += "assistant: " + mgFn(@"assistant") + "\n";
out += "dictation: " + mgFn(@"dictation") + "\n";

var afCapable = new Functor(dlsym(RTLD_DEFAULT, "AFAssistantCapable"), "B");
out += "AFAssistantCapable: " + afCapable() + "\n";

var dictCapable = new Functor(dlsym(RTLD_DEFAULT, "AFDictationCapable"), "B");
out += "AFDictationCapable: " + dictCapable() + "\n";

var conn = objc_getClass("AFConnection");
var err = new (typedef id *);
var supp = [conn assistantIsSupportedForLanguageCode:@"en-US" error:err];
out += "AFConnection supp: " + supp + "\n";

var ac = [objc_getClass("SBAssistantController") sharedInstance];
var pc = [ac pluginController];
if (pc) {
    out += "pc supportedAndEnabled: " + [pc supportedAndEnabled] + "\n";
}
out += "ac pluginSupportedAndEnabled: " + [ac pluginSupportedAndEnabled] + "\n";

[out writeToFile:@"/tmp/hook_test.txt" atomically:YES encoding:4 error:nil];
