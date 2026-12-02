import ctypes

p = (ctypes.c_char * 16).from_address(0x35ec8b72)
print [hex(ord(c)) for c in p]
