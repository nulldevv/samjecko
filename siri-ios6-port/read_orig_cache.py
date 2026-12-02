import struct
import mmap

cache_path = "/System/Library/Caches/com.apple.dyld/dyld_shared_cache_armv7"
f = open(cache_path, "rb")
mm = mmap.mmap(f.fileno(), 0, access=mmap.ACCESS_READ)

hdr = mm[:128]
mappingOffset, mappingCount, imagesOffset, imagesCount = struct.unpack('<4I', hdr[16:32])
print "imagesCount:", imagesCount

targets = [
    "/System/Library/PrivateFrameworks/SAObjects.framework/SAObjects",
    "/System/Library/PrivateFrameworks/AssistantServices.framework/AssistantServices",
    "/System/Library/PrivateFrameworks/AssistantUI.framework/AssistantUI",
    "/usr/lib/libAWDProtobufSiri.dylib",
]

for i in range(imagesCount):
    img_info = mm[imagesOffset + i*32 : imagesOffset + (i+1)*32]
    addr, modTime, inode, pathOffset, pad = struct.unpack('<QQQII', img_info)
    end = mm.find('\x00', pathOffset)
    p = mm[pathOffset:end]
    if p in targets:
        print "\n=== " + p + " ==="
        print "target_addr:", hex(addr)
        file_offset = addr - 0x30000000
        mh_bytes = mm[file_offset : file_offset + 28]
        magic, cputype, cpusubtype, filetype, ncmds, sizeofcmds, flags = struct.unpack('<7I', mh_bytes)
        cmd_bytes = mm[file_offset + 28 : file_offset + 28 + sizeofcmds]
        pos = 0
        for _ in range(ncmds):
            cmd, cmdsize = struct.unpack('<2I', cmd_bytes[pos : pos + 8])
            if cmd == 1:
                body = cmd_bytes[pos + 8 : pos + cmdsize]
                segname = body[:16].split('\x00')[0]
                vmaddr, vmsize, fileoff, filesize = struct.unpack('<4I', body[16:32])
                print "  Seg %-12s: vmaddr=%-10s vmsize=%-10s fileoff=%-10s filesize=%-10s" % (
                    segname, hex(vmaddr), hex(vmsize), hex(fileoff), hex(filesize)
                )
            pos += cmdsize
