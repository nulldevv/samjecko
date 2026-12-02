import struct

with open('/tmp/System/Library/PrivateFrameworks/AssistantUI.framework/AssistantUI', 'rb') as f:
    buf = f.read()

offset = 28
ncmds = struct.unpack('<I', buf[16:20])[0]
for _ in range(ncmds):
    cmd, cmdsz = struct.unpack('<II', buf[offset:offset+8])
    if cmd == 1:
        segname = buf[offset+8:offset+24].split(b'\0')[0].decode()
        vmaddr, vmsize, fileoff, filesize = struct.unpack('<IIII', buf[offset+24:offset+40])
        print(f"SEG: {segname:<12} vm={hex(vmaddr)} sz={hex(vmsize)} fileoff={hex(fileoff)} fsz={hex(filesize)}")
        nsects = struct.unpack('<I', buf[offset+48:offset+52])[0]
        soff = offset + 56
        for s in range(nsects):
            sname = buf[soff:soff+16].split(b'\0')[0].decode()
            addr, size, fo = struct.unpack('<III', buf[soff+32:soff+44])
            print(f"  SECT: {sname:<18} addr={hex(addr)} sz={hex(size)} fo={hex(fo)}")
            soff += 68
    offset += cmdsz
