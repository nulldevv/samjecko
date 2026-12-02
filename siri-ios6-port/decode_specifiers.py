import struct

with open(r'C:\path\to\siri-ios6-port\Preferences_ipad2', 'rb') as f:
    data = f.read()

regs = {}
# Look through text section
for pc_off in range(0x29e8 - 0x1000, 0x4ae70, 2):
    pc = pc_off + 0x1000 + 4
    w1 = struct.unpack('<H', data[pc_off:pc_off+2])[0]
    if (w1 & 0xf800) in (0xe800, 0xf000, 0xf800):
        if pc_off + 4 > len(data): break
        w2 = struct.unpack('<H', data[pc_off+2:pc_off+4])[0]
        # movw: 1111 0 i 10 0100 imm4 | 0 imm3 Rd imm8
        if (w1 & 0xfbf0) == 0xf240 and (w2 & 0x8000) == 0:
            i = (w1 >> 10) & 1
            imm4 = w1 & 0xf
            imm3 = (w2 >> 12) & 0x7
            imm8 = w2 & 0xff
            rd = (w2 >> 8) & 0xf
            regs[rd] = (imm4 << 12) | (i << 11) | (imm3 << 8) | imm8
        # movt: 1111 0 i 10 1100 imm4 | 0 imm3 Rd imm8
        elif (w1 & 0xfbf0) == 0xf2c0 and (w2 & 0x8000) == 0:
            i = (w1 >> 10) & 1
            imm4 = w1 & 0xf
            imm3 = (w2 >> 12) & 0x7
            imm8 = w2 & 0xff
            rd = (w2 >> 8) & 0xf
            val = (imm4 << 12) | (i << 11) | (imm3 << 8) | imm8
            if rd in regs:
                regs[rd] = (val << 16) | (regs[rd] & 0xffff)
    else:
        # 16-bit thumb add Rd, pc: 44 78..7f
        if (w1 & 0xfff8) == 0x4478:
            rd = w1 & 0x7
            if rd in regs:
                res = (regs[rd] + pc) & 0xffffffff
                if 0x6f194 <= res < 0x730b4:
                    isa, flags, sptr, slen = struct.unpack('<IIII', data[res-0x1000:res-0x1000+16])
                    s = data[sptr-0x1000:sptr-0x1000+slen].decode('ascii', 'ignore')
                    if 'Assistant' in s:
                        print(f'{hex(pc-4)}: r{rd} = CFString "{s}" ({hex(res)})')

def print_sel(pc, imm, label):
    addr = pc + 4 + imm
    sel_ptr = struct.unpack('<I', data[addr - 0x1000 : addr - 0x1000 + 4])[0]
    sel_name = data[sel_ptr - 0x1000:].split(b'\x00')[0].decode('ascii', 'ignore')
    print(f'{label} at {hex(pc)}: {sel_name}')

def print_cfstr(pc, imm, label):
    addr = pc + 4 + imm
    isa, flags, sptr, slen = struct.unpack('<IIII', data[addr - 0x1000 : addr - 0x1000 + 16])
    s = data[sptr-0x1000:sptr-0x1000+slen].decode('ascii', 'ignore')
    print(f'{label} at {hex(pc)}: CFString "{s}"')

print_cfstr(0x213ce, 0x4fbf2, 'String at 213ce')
print_sel(0x213de, 0x4b84e, 'Selector at 213de')
print_sel(0x213f4, 0x4c134, 'Selector at 213f4')
