var fnPtr = dlsym(RTLD_DEFAULT, "AFAssistantCapable");
var fn = new Functor(fnPtr, "B");
var res = fn();
var out = "AFAssistantCapable(): " + res + "\n";
[out writeToFile:@"/tmp/afcapable_res.txt" atomically:YES encoding:4 error:nil];
