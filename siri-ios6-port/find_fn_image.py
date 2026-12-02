import ctypes

# Loop through all dyld images and check their range
lib = ctypes.CDLL(None)
_dyld_image_count = lib._dyld_image_count
_dyld_image_count.restype = ctypes.c_uint32

_dyld_get_image_name = lib._dyld_get_image_name
_dyld_get_image_name.restype = ctypes.c_char_p
_dyld_get_image_name.argtypes = [ctypes.c_uint32]

_dyld_get_image_header = lib._dyld_get_image_header
_dyld_get_image_header.restype = ctypes.c_void_p
_dyld_get_image_header.argtypes = [ctypes.c_uint32]

cnt = _dyld_image_count()
target = 0x3c022c9c
print "Total images:", cnt

for i in range(cnt):
    name = _dyld_get_image_name(i)
    hdr = _dyld_get_image_header(i)
    if "Graphics" in name or "Gestalt" in name or "Core" in name or "lib" in name:
        if abs(hdr - target) < 0x2000000:
            print "%x: %s" % (hdr, name)
