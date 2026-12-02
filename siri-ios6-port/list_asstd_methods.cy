function printMethods(clsName) {
    var cls = objc_getClass(clsName);
    if (!cls) return clsName + ": not found\n";
    var count = new int;
    var list = class_copyMethodList(cls, count);
    var res = clsName + " instance methods:\n";
    for (var i = 0; i < *count; i++) {
        var m = list[i];
        res += "  " + sel_getName(method_getName(m)) + "\n";
    }
    return res;
}

var out = printMethods("ADSpeechManager") + "\n" + printMethods("ADCommandCenter");
[out writeToFile:@"/tmp/asstd_methods.txt" atomically:YES encoding:4 error:nil];
