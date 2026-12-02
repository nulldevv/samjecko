var out = "stub words:\n";
for (var i = 0; i < 4; i++) {
    var val = *(typedef unsigned int *)(0x35ec8b70 + i * 4);
    out += i + ": 0x" + val.toString(16) + "\n";
}
[out writeToFile:@"/tmp/stub_words.txt" atomically:YES encoding:4 error:nil];
