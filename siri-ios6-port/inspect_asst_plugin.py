import struct

with open(r'C:\path\to\siri-ios6-port\Assistant', 'rb') as f:
    buf = f.read()

offset = 28
ncmds = struct.unpack('<I', buf[16:20])[0]
for _ in range(ncmds):
    cmd, cmdsz = struct.unpack('<II', buf[offset:offset+8])
    if cmd == 1:
        segname = buf[offset+8:offset+24].split(b'\0')[0].decode()
        vmaddr, vmsize, fileoff, filesize = struct.unpack('<4I', buf[offset+24:offset+40])
        print(f"Seg {segname:<12}: vm={hex(vmaddr)} vmsz={hex(vmsize)} fileoff={hex(fileoff)} fsz={hex(filesize)}")
    offset += cmdsz
