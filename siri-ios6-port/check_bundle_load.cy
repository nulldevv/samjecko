var b = [NSBundle bundleWithPath:@"/System/Library/SpringBoardPlugins/Assistant.uibundle"];
var err = new (typedef id *);
var ok = [b loadAndReturnError:err];
var errObj = *err;
var out = "ok: " + ok + "\n";
out += "err: " + (errObj ? [errObj description] : "NONE") + "\n";
out += "userInfo: " + (errObj ? [[errObj userInfo] description] : "NONE") + "\n";
[out writeToFile:@"/tmp/bundle_err.txt" atomically:YES encoding:4 error:nil];
