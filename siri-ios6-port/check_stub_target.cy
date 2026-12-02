var dladdr = dlsym(RTLD_DEFAULT, "dladdr");
var dladdrFn = new Functor(dladdr, "i^v^v");
var info = malloc(16);
dladdrFn(0x35ec8b70, info);
var fname = *(typedef char **)(info);
var sname = *(typedef char **)(info + 8);
var out = "fname: " + (fname ? [NSString stringWithUTF8String:fname] : "NONE") + "\n";
out += "sname: " + (sname ? [NSString stringWithUTF8String:sname] : "NONE") + "\n";

var ptr = *(typedef int *)(0x35ec8b70);
out += "code: 0x" + ptr.toString(16) + "\n";

[out writeToFile:@"/tmp/stub_info.txt" atomically:YES encoding:4 error:nil];
