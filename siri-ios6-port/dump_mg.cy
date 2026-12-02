var ptr = 946271640; // 0x38670598
var data = [NSData dataWithBytes:ptr length:128];
[data writeToFile:@"/tmp/mg_bytes.bin" atomically:YES];
