from __future__ import with_statement
import struct

with open('/System/Library/SpringBoardPlugins/Assistant.uibundle/Assistant', 'rb') as f:
    buf = f.read()

magic, cputype, cpusubtype, filetype, ncmds, sizeofcmds, flags = struct.unpack('<IIIIIII', buf[:28])
offset = 28
for i in range(ncmds):
    cmd, cmdsize = struct.unpack('<II', buf[offset:offset+8])
    if cmd in [0xc, 0xd, 0x8000001c, 0x18, 0x80000018]:
        stroff = struct.unpack('<I', buf[offset+8:offset+12])[0]
        name = buf[offset+stroff:buf.find('\0', offset+stroff)]
        print hex(cmd), name
    offset += cmdsize
