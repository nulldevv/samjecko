var ptr = 904657328; // 0x35ebf9b0
var data = [NSData dataWithBytes:ptr length:64];
[data writeToFile:@"/tmp/afcapable_bytes.bin" atomically:YES];
