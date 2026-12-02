import struct
import mmap

cache_path = r"C:\path\to\siri-ios6-port\dyld_shared_cache_armv7"
with open(cache_path, 'rb') as f:
    mm = mmap.mmap(f.fileno(), 0, access=mmap.ACCESS_READ)
    hdr = mm[:128]
    mappingOffset, mappingCount, imagesOffset, imagesCount = struct.unpack('<4I', hdr[16:32])
    for i in range(imagesCount):
        img_info = mm[imagesOffset + i*32 : imagesOffset + (i+1)*32]
        addr, modTime, inode, pathOffset, pad = struct.unpack('<QQQII', img_info)
        end = mm.find(b'\x00', pathOffset)
        p = mm[pathOffset:end].decode('utf-8', errors='ignore')
        if "UIKit.framework/UIKit" in p or "CoreFoundation.framework/CoreFoundation" in p:
            print(f"iPad mini: {p} -> {hex(addr)}")
