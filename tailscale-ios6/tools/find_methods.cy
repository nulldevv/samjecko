var ctrl = [SBUIController sharedInstance];
var count = 0;
var methods = class_copyMethodList([ctrl class], &count);
for (var i = 0; i < count; i++) {
    var sel = method_getName(methods[i]);
    var name = sel_getName(sel);
    if (name.indexOf("activateApplication") != -1 || name.indexOf("launch") != -1) {
        print("SBUIController method: " + name);
    }
}
free(methods);
