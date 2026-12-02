import struct

with open('/tmp/SpringBoard_ipad2', 'rb') as f:
    buf = f.read()

magic, cputype, cpusubtype, filetype, ncmds, sizeofcmds, flags = struct.unpack('<IIIIIII', buf[:28])
offset = 28
symoff = 0
nsyms = 0
stroff = 0
indirect_syms_off = 0

for _ in range(ncmds):
    cmd, cmdsize = struct.unpack('<II', buf[offset:offset+8])
    if cmd == 1:
        nsects = struct.unpack('<I', buf[offset+48:offset+52])[0]
        sect_off = offset + 56
        for _ in range(nsects):
            sname = buf[sect_off:sect_off+16].split(b'\0')[0].decode()
            addr, size, offset_s, align, reloff, nreloc, flags_s = struct.unpack('<IIIIIII', buf[sect_off+32:sect_off+60])
            reserved1, reserved2 = struct.unpack('<II', buf[sect_off+60:sect_off+68])
            if sname == '__lazy_symbol':
                la_addr = addr
                la_size = size
                la_reserved1 = reserved1
            sect_off += 68
    elif cmd == 2:
        symoff, nsyms, stroff, strsize = struct.unpack('<IIII', buf[offset+8:offset+24])
    elif cmd == 11:
        indirect_syms_off = struct.unpack('<I', buf[offset+60:offset+64])[0]
    offset += cmdsize

# In __symbolstub1, stub at 0x213b48:
# 213b48: ldr pc, [pc, #0xf4]
# pc = 0x213b48 + 8 = 0x213b50
# 0x213b50 + 0xf4 = 0x213c44 -> wait, 0x213c44 is in __symbolstub1?
# Wait! In ARM mode, ldr pc, [pc, #imm]
# Wait, lazy symbol pointer for 0x213b48 is in __DATA.__lazy_symbol (0x214000)
# Let's check offset from 0x213304 (__symbolstub1 start):
stub_idx = (0x213b48 - 0x213304) // 16 # or 12?
# Let's check how many bytes per stub:
# in check_stub.py: bytes were f4fc9fe5 repeated every 4 bytes or 16 bytes?
# 0x213b48: f4fc9fe5 -> ldr pc, [pc, #0xcf4]?
# Let's inspect __symbolstub1!
target_lazy_ptr = 0x214000 + (0x213b48 - 0x213304) # if 1:1
print("Target lazy ptr:", hex(target_lazy_ptr))
idx = (target_lazy_ptr - la_addr) // 4
indirect_idx = la_reserved1 + idx
sym_idx = struct.unpack('<I', buf[indirect_syms_off + indirect_idx * 4 : indirect_syms_off + indirect_idx * 4 + 4])[0]
n_strx = struct.unpack('<I', buf[symoff + sym_idx * 12 : symoff + sym_idx * 12 + 4])[0]
sym_name = buf[stroff + n_strx : buf.find(b'\0', stroff + n_strx)].decode()
print(f"Symbol for 0x213b48: {sym_name}")
