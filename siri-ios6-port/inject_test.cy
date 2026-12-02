var cls = objc_getClass("NSBundle");
var sel = @selector(assistantUILocalizedStringForKey:table:);
var imp = new Functor(function(self, _cmd, key, table) {
    return [self localizedStringForKey:key value:key table:table];
}, "@@:@@");
var ok = class_addMethod(cls, sel, imp, "@@:@@");

var sel2 = @selector(assistantUIBundle);
var imp2 = new Functor(function(self, _cmd) {
    return [NSBundle bundleWithPath:@"/System/Library/PrivateFrameworks/AssistantUI.framework"];
}, "@@:");
class_addMethod(cls, sel2, imp2, "@@:");

var b = [NSBundle mainBundle];
var res = [b assistantUILocalizedStringForKey:@"TEST" table:@"Assistant"];
var out = "Method added: " + ok + ", Result: " + res + "\n";
[out writeToFile:@"/tmp/inject_status.txt" atomically:YES encoding:4 error:nil];
