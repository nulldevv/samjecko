import ctypes

p = (ctypes.c_char * 8).from_address(0x35ebf998 + 22)
print [hex(ord(c)) for c in p]
