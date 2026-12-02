var fnPtr1 = dlsym(RTLD_DEFAULT, "AFAssistantCapable");
var fnPtr2 = dlsym(RTLD_DEFAULT, "AFDictationCapable");
var fn1 = fnPtr1 ? new Functor(fnPtr1, "B") : null;
var fn2 = fnPtr2 ? new Functor(fnPtr2, "B") : null;
var out = "AFAssistantCapable: " + (fn1 ? fn1() : "NOT FOUND") + "\n";
out += "AFDictationCapable: " + (fn2 ? fn2() : "NOT FOUND") + "\n";
[out writeToFile:@"/tmp/af_cap_res.txt" atomically:YES encoding:4 error:nil];
