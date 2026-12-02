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

var pm = [objc_getClass("SBUIPluginManager") sharedInstance];
var res = [pm handleActivationEvent:1];

var out = "handleActivationEvent 1 result: " + res + "\n";
[out writeToFile:@"/tmp/activation_res.txt" atomically:YES encoding:4 error:nil];
