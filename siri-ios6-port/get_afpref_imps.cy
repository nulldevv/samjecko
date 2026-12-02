var cls = objc_getClass("AFPreferences");
var sel1 = @selector(dictationIsEnabled);
var sel2 = @selector(setDictationIsEnabled:);

var m1 = class_getInstanceMethod(cls, sel1);
var m2 = class_getInstanceMethod(cls, sel2);

var imp1 = method_getImplementation(m1);
var imp2 = method_getImplementation(m2);

var out = "dictationIsEnabled IMP: " + imp1 + "\n";
out += "setDictationIsEnabled: IMP: " + imp2 + "\n";

// Read first 64 bytes of each function
var p1 = (typedef unsigned char *)(imp1 & ~1);
out += "Bytes imp1: ";
for (var i = 0; i < 48; i++) {
    var b = p1[i].toString(16);
    if (b.length == 1) b = "0" + b;
    out += b + " ";
}
out += "\nBytes imp2: ";
var p2 = (typedef unsigned char *)(imp2 & ~1);
for (var i = 0; i < 48; i++) {
    var b = p2[i].toString(16);
    if (b.length == 1) b = "0" + b;
    out += b + " ";
}
out += "\n";

[out writeToFile:@"/tmp/afpref_imps.txt" atomically:YES encoding:4 error:nil];
