from __future__ import with_statement
import struct

with open('/tmp/AssistantUI.fixed', 'rb') as f:
    buf = f.read()

offset = 28
ncmds = struct.unpack('<I', buf[16:20])[0]
for _ in range(ncmds):
    cmd, cmdsz = struct.unpack('<II', buf[offset:offset+8])
    if cmd == 1:
        segname = buf[offset+8:offset+24].split('\0')[0]
        nsects = struct.unpack('<I', buf[offset+48:offset+52])[0]
        soff = offset + 56
        for s in range(nsects):
            sname = buf[soff:soff+16].split('\0')[0]
            addr, size, fileoff = struct.unpack('<III', buf[soff+32:soff+44])
            print "%-10s %-18s addr=%x sz=%x fileoff=%x" % (segname, sname, addr, size, fileoff)
            soff += 68
    offset += cmdsz
