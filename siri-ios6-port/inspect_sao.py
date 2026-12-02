from __future__ import with_statement
import struct

with open('/System/Library/PrivateFrameworks/SAObjects.framework/SAObjects', 'rb') as f:
    buf = f.read()

magic, cputype, cpusubtype, filetype, ncmds, sizeofcmds, flags = struct.unpack('<IIIIIII', buf[:28])
offset = 28
for _ in range(ncmds):
    cmd, cmdsz = struct.unpack('<II', buf[offset:offset+8])
    if cmd == 1:
        segname = buf[offset+8:offset+24].split('\0')[0]
        vmaddr, vmsize, fileoff, filesize = struct.unpack('<4I', buf[offset+24:offset+40])
        print "%-12s vm=%x..%x fileoff=%x..%x" % (segname, vmaddr, vmaddr+vmsize, fileoff, fileoff+filesize)
    offset += cmdsz
