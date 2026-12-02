var dlopen = dlsym(RTLD_DEFAULT, "dlopen");
var dlerror = dlsym(RTLD_DEFAULT, "dlerror");
var dlopenFn = new Functor(dlopen, "^v*i");
var dlerrorFn = new Functor(dlerror, "*");

var handle1 = dlopenFn("/System/Library/SpringBoardPlugins/Assistant.uibundle/Assistant", 1);
var err1 = dlerrorFn();
var errStr1 = err1 ? [NSString stringWithUTF8String:err1] : "NONE";

var out = "handle1: " + handle1 + ", err: " + errStr1 + "\n";

var handle9 = dlopenFn("/System/Library/SpringBoardPlugins/Assistant.uibundle/Assistant", 9);
var err9 = dlerrorFn();
var errStr9 = err9 ? [NSString stringWithUTF8String:err9] : "NONE";
out += "handle9: " + handle9 + ", err: " + errStr9 + "\n";

[out writeToFile:@"/tmp/bundle_dlerror.txt" atomically:YES encoding:4 error:nil];
