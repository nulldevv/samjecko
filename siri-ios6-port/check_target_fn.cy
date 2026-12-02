var dladdr = dlsym(RTLD_DEFAULT, "dladdr");
var dladdrFn = new Functor(dladdr, "i^v^v");
var info = malloc(16);
var target = 904642248 + 0x14 + 4 + 0x3ad0; // 0x35ebb9b0
dladdrFn(target, info);
var fname = *(typedef char **)(info);
var sname = *(typedef char **)(info + 8);
var out = "target: " + target + " (0x" + target.toString(16) + ")\n";
out += "fname: " + (fname ? [NSString stringWithUTF8String:fname] : "NONE") + "\n";
out += "sname: " + (sname ? [NSString stringWithUTF8String:sname] : "NONE") + "\n";
[out writeToFile:@"/tmp/target_fn.txt" atomically:YES encoding:4 error:nil];
