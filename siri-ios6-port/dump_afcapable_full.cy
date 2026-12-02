var ptr = 904657328 + 0x2c; // 0x35ebf9dc
var data = [NSData dataWithBytes:ptr length:128];
[data writeToFile:@"/tmp/afcapable_full.bin" atomically:YES];
