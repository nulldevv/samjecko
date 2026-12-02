import struct

with open(r'C:\path\to\siri-ios6-port\AssistantUI.rebased', 'rb') as f:
    buf = f.read()

offset = 28
ncmds = struct.unpack('<I', buf[16:20])[0]
bind_off = 0
bind_size = 0
for _ in range(ncmds):
    cmd, cmdsize = struct.unpack('<II', buf[offset:offset+8])
    if cmd in (0x22, 0x80000022):
        rebase_off, rebase_size, bind_off, bind_size, weak_bind_off, weak_bind_size, lazy_bind_off, lazy_bind_size, export_off, export_size = struct.unpack('<10I', buf[offset+8:offset+48])
    offset += cmdsize

print(f"bind_off: {hex(bind_off)}, bind_size: {hex(bind_size)}")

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

p = bind_off
end = bind_off + bind_size
seg_idx = 0
seg_offset = 0
symbol = ""
bound = []

while p < end:
    byte = buf[p]
    p += 1
    opcode = byte & 0xf0
    imm = byte & 0x0f
    
    if opcode == 0x00: # DONE
        pass
    elif opcode == 0x10: # SET_DYLIB_ORDINAL_IMM
        pass
    elif opcode == 0x20: # SET_DYLIB_ORDINAL_ULEB
        ord_val, p = read_uleb(p)
    elif opcode == 0x30: # SET_DYLIB_SPECIAL_IMM
        pass
    elif opcode == 0x40: # SET_SYMBOL_TRAILING_FLAGS_IMM
        sym_end = buf.find(b'\x00', p)
        symbol = buf[p:sym_end].decode('ascii', errors='ignore')
        p = sym_end + 1
    elif opcode == 0x50: # SET_TYPE_IMM
        pass
    elif opcode == 0x60: # SET_ADDEND_SLEB
        pass
    elif opcode == 0x70: # SET_SEGMENT_AND_OFFSET_ULEB
        seg_idx = imm
        seg_offset, p = read_uleb(p)
    elif opcode == 0x80: # ADD_ADDR_ULEB
        v, p = read_uleb(p)
        seg_offset += v
    elif opcode == 0x90: # DO_BIND
        bound.append((seg_offset, symbol))
        seg_offset += 4
    elif opcode == 0xa0: # DO_BIND_ADD_ADDR_ULEB
        bound.append((seg_offset, symbol))
        v, p = read_uleb(p)
        seg_offset += 4 + v
    elif opcode == 0xb0: # DO_BIND_ADD_ADDR_IMM_SCALED
        bound.append((seg_offset, symbol))
        seg_offset += 4 + imm * 4
    elif opcode == 0xc0: # DO_BIND_ULEB_TIMES_SKIPPING_ULEB
        count, p = read_uleb(p)
        skip, p = read_uleb(p)
        for _ in range(count):
            bound.append((seg_offset, symbol))
            seg_offset += 4 + skip

print(f"Total bound symbols in AssistantUI: {len(bound)}")
print("Sample bindings in __DATA:")
for off, sym in bound[:15]:
    print(f"  __DATA + {hex(off)}: {sym}")
print("Last 10 bindings:")
for off, sym in bound[-10:]:
    print(f"  __DATA + {hex(off)}: {sym}")
