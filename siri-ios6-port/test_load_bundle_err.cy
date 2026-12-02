var b = [NSBundle bundleWithPath:@"/System/Library/SpringBoardPlugins/Assistant.uibundle"];
var err = new (typedef id *);
var ok = [b loadAndReturnError:err];
var errObj = *err;
var out = "ok: " + ok + "\n";
out += "errObj: " + (errObj ? [errObj description] : "NONE") + "\n";
out += "isLoaded: " + [b isLoaded] + "\n";
out += "principalClass: " + [b principalClass] + "\n";
[out writeToFile:@"/tmp/load_bundle_err.txt" atomically:YES encoding:4 error:nil];
