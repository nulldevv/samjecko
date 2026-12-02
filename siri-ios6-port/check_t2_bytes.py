import ctypes

p = (ctypes.c_char * 32).from_address(0x35ebf998)
print [hex(ord(c)) for c in p]
