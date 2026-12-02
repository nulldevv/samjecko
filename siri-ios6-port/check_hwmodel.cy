var mgCopy = dlsym(RTLD_DEFAULT, "MGCopyAnswer");
var fn2 = new Functor(mgCopy, "@@");
var out = "HWModelStr: " + fn2(@"HWModelStr") + "\n";
out += "DeviceClass: " + fn2(@"DeviceClass") + "\n";
out += "ProductType: " + fn2(@"ProductType") + "\n";
out += "ModelNumber: " + fn2(@"ModelNumber") + "\n";
[out writeToFile:@"/tmp/hwmodel.txt" atomically:YES encoding:4 error:nil];
