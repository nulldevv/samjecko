import struct

with open('/tmp/SpringBoard_ipad2', 'rb') as f:
    buf = f.read()

magic, cputype, cpusubtype, filetype, ncmds, sizeofcmds, flags = struct.unpack('<IIIIIII', buf[:28])
offset = 28
for _ in range(ncmds):
    cmd, cmdsize = struct.unpack('<II', buf[offset:offset+8])
    if cmd == 1:
        nsects = struct.unpack('<I', buf[offset+48:offset+52])[0]
        sect_off = offset + 56
        for _ in range(nsects):
            sname = buf[sect_off:sect_off+16].split(b'\0')[0].decode()
            segname = buf[sect_off+16:sect_off+32].split(b'\0')[0].decode()
            addr, size, offset_s = struct.unpack('<III', buf[sect_off+32:sect_off+44])
            print(f"{segname}.{sname}: addr={hex(addr)} size={hex(size)}")
            sect_off += 68
    offset += cmdsize
