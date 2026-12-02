var dladdr = dlsym(RTLD_DEFAULT, "dladdr");
var dladdrFn = new Functor(dladdr, "i^v^v");
var info = malloc(16);
dladdrFn(946271641, info);
var fname = *(typedef char **)(info);
var sname = *(typedef char **)(info + 8);
var out = "fname: " + (fname ? [NSString stringWithUTF8String:fname] : "NONE") + "\n";
out += "sname: " + (sname ? [NSString stringWithUTF8String:sname] : "NONE") + "\n";
[out writeToFile:@"/tmp/dlsym_target.txt" atomically:YES encoding:4 error:nil];
