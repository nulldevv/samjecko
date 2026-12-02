import struct

with open(r'C:\path\to\siri-ios6-port\AssistantUI.splitseg', 'rb') as f:
    buf = f.read()

data_bytes = buf[0x15000 : 0x15000 + 0x4000]

other_ptrs = []
for i in range(0, len(data_bytes), 4):
    val = struct.unpack('<I', data_bytes[i:i+4])[0]
    if 0x30000000 <= val < 0x3f000000:
        if not (0x33cdd000 <= val < 0x33cf2000) and not (0x39e76000 <= val < 0x39e7a000):
            other_ptrs.append((i, val))

print(f"Sample of other_ptrs (total {len(other_ptrs)}):")
for off, val in other_ptrs[:20]:
    print(f"  __DATA + {hex(off)}: {hex(val)}")
