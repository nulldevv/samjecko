import ctypes

p = (ctypes.c_char_p).from_address(0x355a37d1)
print "String at 0x355a37d1:", p.value
