var ptr = 904642248; // 0x35eb7ec8
var data = [NSData dataWithBytes:ptr length:128];
[data writeToFile:@"/tmp/afconn_bytes.bin" atomically:YES];
