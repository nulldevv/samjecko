var cls = objc_getClass("AFConnection");
var sel = @selector(assistantIsSupportedForLanguageCode:error:);
var m = class_getClassMethod(cls, sel);
var imp = method_getImplementation(m);

var out = "AFConnection assistantIsSupportedForLanguageCode:error: IMP: " + imp + " (" + (imp).toString(16) + ")\n";

var p = (typedef unsigned char *)(imp & ~1);
out += "Bytes: ";
for (var i = 0; i < 64; i++) {
    var b = p[i].toString(16);
    if (b.length == 1) b = "0" + b;
    out += b + " ";
}
out += "\n";

[out writeToFile:@"/tmp/afconn_disasm.txt" atomically:YES encoding:4 error:nil];
