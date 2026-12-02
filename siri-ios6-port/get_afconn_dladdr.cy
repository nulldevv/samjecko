var dladdr = dlsym(RTLD_DEFAULT, "dladdr");
var dladdrFn = new Functor(dladdr, "i^v^v");
var info = malloc(16); // Dl_info: dli_fname, dli_fbase, dli_sname, dli_saddr
dladdrFn(904642248, info);
var fname = *(typedef char **)(info);
var sname = *(typedef char **)(info + 8);
var out = "fname: " + (fname ? [NSString stringWithUTF8String:fname] : "NONE") + "\n";
out += "sname: " + (sname ? [NSString stringWithUTF8String:sname] : "NONE") + "\n";
[out writeToFile:@"/tmp/afconn_dladdr.txt" atomically:YES encoding:4 error:nil];
