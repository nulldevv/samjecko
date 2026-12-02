extern "C" {
    struct Dl_info {
        const char *dli_fname;
        void *dli_fbase;
        const char *dli_sname;
        void *dli_saddr;
    };
    int dladdr(const void *, Dl_info *);
}

var info = new Dl_info;
dladdr((void *)0x35ec2498, info);
var out = "fname: " + *info.dli_fname + "\n";
out += "fbase: " + info.dli_fbase + "\n";
out += "sname: " + (*info.dli_sname ? *info.dli_sname : "null") + "\n";
out += "saddr: " + info.dli_saddr + "\n";
[out writeToFile:@"/tmp/dladdr_out.txt" atomically:YES encoding:4 error:nil];
