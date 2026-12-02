var cls = objc_getMetaClass("AFConnection");
var m = class_getClassMethod(objc_getClass("AFConnection"), @selector(assistantIsSupportedForLanguageCode:error:));
var imp = method_getImplementation(m);
var out = "AFConnection class method imp: " + imp + "\n";
[out writeToFile:@"/tmp/afconn_imp.txt" atomically:YES encoding:4 error:nil];
