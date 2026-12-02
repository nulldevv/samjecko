var cls = objc_getClass("SBPluginManager");
var count = new (typedef unsigned int *);
var methods = class_copyMethodList(cls, count);
var out = "Methods of SBPluginManager:\n";
for (var i = 0; i < *count; i++) {
    var sel = method_getName(methods[i]);
    out += sel_getName(sel) + "\n";
}
[out writeToFile:@"/tmp/plugin_mgr_methods.txt" atomically:YES encoding:4 error:nil];
