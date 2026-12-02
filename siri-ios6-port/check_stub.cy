var dladdr = dlsym(RTLD_DEFAULT, "dladdr");
var dladdrFn = new Functor(dladdr, "i^v^v");
var info = malloc(16);
// In Thumb, blx imm is PC + offset.
// Let's read the stub at 0x35ebf9dc + 0x16 in AssistantServices
// Or let's check what symbols AssistantServices imports from libMobileGestalt!
var mg = dlsym(RTLD_DEFAULT, "MGCopyAnswer");
var mgCache = dlsym(RTLD_DEFAULT, "MGCopyAnswer_缓");
var out = "MGCopyAnswer: " + mg + "\n";
[out writeToFile:@"/tmp/mg_sym.txt" atomically:YES encoding:4 error:nil];
