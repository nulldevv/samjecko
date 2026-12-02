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

var ac = [objc_getClass("SBAssistantController") sharedInstance];
var loaded = [ac _loadPlugin];
var supp = [ac pluginSupportedAndEnabled];

var out = "ac: " + ac + "\n";
out += "loaded: " + loaded + "\n";
out += "supp: " + supp + "\n";

var pm = [objc_getClass("SBUIPluginManager") sharedInstance];
var evtRes = [pm handleActivationEvent:1];
out += "handleActivationEvent 1: " + evtRes + "\n";

[out writeToFile:@"/tmp/live_siri_test.txt" atomically:YES encoding:4 error:nil];
