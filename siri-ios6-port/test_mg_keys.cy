var mgCopy = dlsym(RTLD_DEFAULT, "MGCopyAnswer");
var fn = new Functor(mgCopy, "@@");
var keys = [
    @"assistant",
    @"dictation",
    @"front-facing-camera",
    @"ipad",
    @"UnifiedIPod",
    @"720p",
    @"microphone"
];
var out = "";
for (var i = 0; i < keys.length; i++) {
    var k = keys[i];
    var v = fn(k);
    out += k + ": " + v + "\n";
}
[out writeToFile:@"/tmp/mg_test_keys.txt" atomically:YES encoding:4 error:nil];
