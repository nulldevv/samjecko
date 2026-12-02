import struct

with open(r'C:\path\to\siri-ios6-port\AssistantUI.splitseg', 'rb') as f:
    buf = f.read()

# text: 0x33cdd000 .. 0x33cf2000 (size 0x15000)
# data: 0x39e76000 .. 0x39e7a000 (size 0x4000)
# data is at file offset 0x15000 in buf
data_bytes = buf[0x15000 : 0x15000 + 0x4000]

text_ptrs = []
data_ptrs = []
other_ptrs = []

for i in range(0, len(data_bytes), 4):
    val = struct.unpack('<I', data_bytes[i:i+4])[0]
    if 0x33cdd000 <= val < 0x33cf2000:
        text_ptrs.append((i, val))
    elif 0x39e76000 <= val < 0x39e7a000:
        data_ptrs.append((i, val))
    elif 0x30000000 <= val < 0x3f000000:
        other_ptrs.append((i, val))

print(f"Total pointers in __DATA (4096 words):")
print(f"  Pointers to __TEXT: {len(text_ptrs)}")
print(f"  Pointers to __DATA: {len(data_ptrs)}")
print(f"  Pointers to other shared cache libs: {len(other_ptrs)}")
