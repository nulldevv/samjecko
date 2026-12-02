struct Dl_info { const char *dli_fname; void *dli_fbase; const char *dli_sname; void *dli_saddr; };
var info = new Dl_info;
dladdr((void*)0x9f877, info);
var res = "fname: " + (info->dli_fname ? *info->dli_fname : "null") + " sname: " + (info->dli_sname ? *info->dli_sname : "null");
[res writeToFile:@"/tmp/caller.txt" atomically:YES encoding:4 error:nil];
