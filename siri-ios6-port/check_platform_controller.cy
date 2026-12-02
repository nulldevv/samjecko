var pc = [objc_getClass("SBPlatformController") sharedInstance];
var count = new (typedef unsigned int *);
var methods = class_copyMethodList(objc_getClass("SBPlatformController"), count);
var out = "Methods of SBPlatformController:\n";
for (var i = 0; i < *count; i++) {
    var sel = method_getName(methods[i]);
    out += sel_getName(sel) + "\n";
}
[out writeToFile:@"/tmp/pc_methods.txt" atomically:YES encoding:4 error:nil];
