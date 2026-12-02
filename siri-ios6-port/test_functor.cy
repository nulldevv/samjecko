var sub = dlopen("/usr/lib/libsubstrate.dylib", 9);
var hookFn = dlsym(sub, "MSHookFunction");
var MSHookFunction = new Functor(hookFn, "v^v^v^^v");

var orig_MGCopyAnswer = new (typedef void *);
var mgCopy = dlsym(RTLD_DEFAULT, "MGCopyAnswer");

var hook_MGCopyAnswer = new Functor(function(prop) {
    if (prop) {
        var str = [prop description];
        if ([str isEqualToString:@"assistant"] || [str isEqualToString:@"dictation"]) {
            return kCFBooleanTrue;
        }
    }
    var orig = new Functor(*orig_MGCopyAnswer, "@@");
    return orig(prop);
}, "@@");

var ret = hook_MGCopyAnswer(@"dictation");
var cfval = new Functor(dlsym(RTLD_DEFAULT, "CFBooleanGetValue"), "B@");
var out = "ret: " + ret + ", pointer: " + (typedef void *)(ret) + "\n";
out += "CFBooleanGetValue(ret): " + cfval(ret) + "\n";
out += "kCFBooleanTrue: " + kCFBooleanTrue + ", ptr: " + (typedef void *)(kCFBooleanTrue) + "\n";
[out writeToFile:@"/tmp/functor_test.txt" atomically:YES encoding:4 error:nil];
