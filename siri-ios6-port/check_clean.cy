var b = [NSBundle bundleWithPath:@"/System/Library/SpringBoardPlugins/Assistant.uibundle"];
var err = new (typedef id *);
var ok = [b loadAndReturnError:err];
var errObj = *err;
var msg = "load: " + ok + "\nerr: " + (errObj ? [errObj description] : "NONE") + "\nuserInfo: " + (errObj ? [[errObj userInfo] description] : "NONE");
[msg writeToFile:@"/tmp/dl_err_clean.txt" atomically:YES encoding:4 error:nil];
