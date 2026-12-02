import ctypes

# Read bytes from 0x3b1cff70 to 0x3b1cffb0
p = (ctypes.c_char * 64).from_address(0x3b1cff70)
bytes_hex = [hex(ord(c)) for c in p]
print "Bytes:", " ".join(bytes_hex)
