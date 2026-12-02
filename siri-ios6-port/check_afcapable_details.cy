var out = "";
var mg = dlsym(RTLD_DEFAULT, "MGGetBoolAnswer");
out += "MGGetBoolAnswer: " + mg + "\n";
if (mg) {
    var fn = new Functor(mg, "B@");
    out += "MG assistant: " + fn(@"assistant") + "\n";
    out += "MG dictation: " + fn(@"dictation") + "\n";
}
var mgCopy = dlsym(RTLD_DEFAULT, "MGCopyAnswer");
out += "MGCopyAnswer: " + mgCopy + "\n";
if (mgCopy) {
    var fn2 = new Functor(mgCopy, "@@");
    out += "MG copy assistant: " + fn2(@"assistant") + "\n";
    out += "MG copy dictation: " + fn2(@"dictation") + "\n";
}
[out writeToFile:@"/tmp/afcapable_details.txt" atomically:YES encoding:4 error:nil];
