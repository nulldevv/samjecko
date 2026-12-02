with open('/tmp/SpringBoard_ipad2', 'rb') as f:
    buf = f.read()

import struct

magic, cputype, cpusubtype, filetype, ncmds, sizeofcmds, flags = struct.unpack('<IIIIIII', buf[:28])
offset = 28
bind_off = 0
bind_size = 0
segments = []

for _ in range(ncmds):
    cmd, cmdsize = struct.unpack('<II', buf[offset:offset+8])
    if cmd == 1:
        segname = buf[offset+8:offset+24].split(b'\0')[0].decode()
        vmaddr, vmsize, fileoff, filesize = struct.unpack('<IIII', buf[offset+24:offset+40])
        segments.append((segname, vmaddr))
    elif cmd == 0x22 or cmd == 0x80000022:
        rebase_off, rebase_size, bind_off, bind_size, weak_bind_off, weak_bind_size, lazy_bind_off, lazy_bind_size, export_off, export_size = struct.unpack('<10I', buf[offset+8:offset+48])
    offset += cmdsize

def read_uleb(p):
    res = 0
    shift = 0
    while True:
        b = buf[p]
        p += 1
        res |= (b & 0x7f) << shift
        if (b & 0x80) == 0:
            break
        shift += 7
    return res, p

def read_sleb(p):
    res = 0
    shift = 0
    while True:
        b = buf[p]
        p += 1
        res |= (b & 0x7f) << shift
        shift += 7
        if (b & 0x80) == 0:
            if b & 0x40:
                res |= -(1 << shift)
            break
    return res, p

p = bind_off
end = bind_off + bind_size
seg_idx = 0
seg_offset = 0
symbol = ""
target_addr = 0x2156d8

while p < end:
    byte = buf[p]
    p += 1
    opcode = byte & 0xf0
    imm = byte & 0x0f
    
    if opcode == 0x00:
        pass
    elif opcode == 0x10:
        pass
    elif opcode == 0x20:
        pass
    elif opcode == 0x30:
        _, p = read_uleb(p)
    elif opcode == 0x40:
        pass
    elif opcode == 0x50:
        s_end = buf.find(b'\0', p)
        symbol = buf[p:s_end].decode('latin1', 'ignore')
        p = s_end + 1
    elif opcode == 0x60:
        _, p = read_sleb(p)
    elif opcode == 0x70:
        seg_idx = imm
        seg_offset, p = read_uleb(p)
    elif opcode == 0x80:
        val, p = read_uleb(p)
        seg_offset += val
    elif opcode == 0x90:
        base = segments[seg_idx][1]
        addr = base + seg_offset
        if 'Capability' in symbol or 'Assistant' in symbol:
            print(f"addr={hex(addr)}: sym='{symbol}'")
        seg_offset += 4
    elif opcode == 0xA0:
        base = segments[seg_idx][1]
        addr = base + seg_offset
        if 'Capability' in symbol or 'Assistant' in symbol:
            print(f"addr={hex(addr)}: sym='{symbol}'")
        val, p = read_uleb(p)
        seg_offset += 4 + val
    elif opcode == 0xB0:
        base = segments[seg_idx][1]
        addr = base + seg_offset
        if 'Capability' in symbol or 'Assistant' in symbol:
            print(f"addr={hex(addr)}: sym='{symbol}'")
        seg_offset += 4 + imm * 4
    elif opcode == 0xC0:
        count, p = read_uleb(p)
        skip, p = read_uleb(p)
        for _ in range(count):
            base = segments[seg_idx][1]
            addr = base + seg_offset
            if 'Capability' in symbol or 'Assistant' in symbol:
                print(f"addr={hex(addr)}: sym='{symbol}'")
            seg_offset += 4 + skip
