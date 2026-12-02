import struct

with open(r'C:\path\to\siri-ios6-port\Assistant', 'rb') as f:
    buf = f.read()

bind_off = 0x5bcac
bind_size = 0x22d0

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
seg_offset = 0
symbol = ""
dylib_ord = 0
aui_binds = []

while p < end:
    byte = buf[p]
    p += 1
    opcode = byte & 0xf0
    imm = byte & 0x0f
    if opcode == 0x10:
        dylib_ord = imm
    elif opcode == 0x20:
        dylib_ord, p = read_uleb(p)
    elif opcode == 0x40:
        sym_end = buf.find(b'\x00', p)
        symbol = buf[p:sym_end].decode('ascii', errors='ignore')
        p = sym_end + 1
    elif opcode == 0x70:
        seg_offset, p = read_uleb(p)
    elif opcode == 0x80:
        v, p = read_uleb(p)
        seg_offset += v
    elif opcode in (0x90, 0xa0, 0xb0):
        if "AFUI" in symbol or "AssistantUI" in symbol:
            aui_binds.append((seg_offset, symbol, dylib_ord))
        if opcode == 0x90: seg_offset += 4
        elif opcode == 0xa0:
            v, p = read_uleb(p)
            seg_offset += 4 + v
        elif opcode == 0xb0:
            seg_offset += 4 + imm * 4

print(f"Total AssistantUI bindings in Assistant: {len(aui_binds)}")
for off, sym, ord_v in aui_binds:
    print(f"  __DATA + {hex(off)}: {sym} (dylib {ord_v})")
