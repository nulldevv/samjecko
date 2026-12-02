var ptr = *(typedef void **)(0x3c01d214);
var cfstr = *(typedef id *)(ptr);
var out = "ptr: " + ptr + "\n";
out += "cfstr: " + cfstr + "\n";
if (cfstr) {
    out += "cfstr val: " + [cfstr description] + "\n";
}
[out writeToFile:@"/tmp/key_name.txt" atomically:YES encoding:4 error:nil];
