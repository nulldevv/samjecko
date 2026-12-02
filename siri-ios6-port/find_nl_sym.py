with open('/tmp/SpringBoard_ipad2', 'rb') as f:
    buf = f.read()

import struct

magic, cputype, cpusubtype, filetype, ncmds, sizeofcmds, flags = struct.unpack('<IIIIIII', buf[:28])
offset = 28
nl_addr = 0
nl_reserved1 = 0

for _ in range(ncmds):
    cmd, cmdsize = struct.unpack('<II', buf[offset:offset+8])
    if cmd == 1:
        nsects = struct.unpack('<I', buf[offset+48:offset+52])[0]
        sect_off = offset + 56
        for _ in range(nsects):
            sname = buf[sect_off:sect_off+16].split(b'\0')[0].decode()
            addr, size, offset_s, align, reloff, nreloc, flags_s = struct.unpack('<IIIIIII', buf[sect_off+32:sect_off+60])
            reserved1, reserved2 = struct.unpack('<II', buf[sect_off+60:sect_off+68])
            if sname == '__nl_symbol_ptr':
                nl_addr = addr
                nl_size = size
                nl_reserved1 = reserved1
                print(f"nl_addr={hex(addr)}, reserved1={reserved1}")
            sect_off += 68
    elif cmd == 2:
        symoff, nsyms, stroff, strsize = struct.unpack('<IIII', buf[offset+8:offset+24])
    elif cmd == 11:
        indirect_syms_off = struct.unpack('<I', buf[offset+60:offset+64])[0]
    offset += cmdsize

target = 0x2156d8
idx = (target - nl_addr) // 4
indirect_idx = nl_reserved1 + idx
sym_idx = struct.unpack('<I', buf[indirect_syms_off + indirect_idx * 4 : indirect_syms_off + indirect_idx * 4 + 4])[0]
n_strx = struct.unpack('<I', buf[symoff + sym_idx * 12 : symoff + sym_idx * 12 + 4])[0]
sym_name = buf[stroff + n_strx : buf.find(b'\0', stroff + n_strx)].decode()
print(f"Symbol at 0x2156d8 is: {sym_name}")
