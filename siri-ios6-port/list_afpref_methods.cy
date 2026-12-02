var cls = objc_getClass("AFPreferences");
var count = new (typedef unsigned int *);
var methods = class_copyMethodList(cls, count);
var out = "Methods of AFPreferences (" + *count + "):\n";
for (var i = 0; i < *count; i++) {
    var sel = method_getName(methods[i]);
    out += sel_getName(sel) + "\n";
}
var meta = object_getClass(cls);
var classMethods = class_copyMethodList(meta, count);
out += "\nClass methods of AFPreferences (" + *count + "):\n";
for (var i = 0; i < *count; i++) {
    var sel = method_getName(classMethods[i]);
    out += sel_getName(sel) + "\n";
}
[out writeToFile:@"/tmp/afpref_methods.txt" atomically:YES encoding:4 error:nil];
