import struct

with open('/tmp/System/Library/PrivateFrameworks/AssistantUI.framework/AssistantUI', 'rb') as f:
    buf = f.read()

# Let's inspect pointers in __DATA
# In AssistantUI:
# __TEXT size is 0x15000
# __DATA is at 0x15000 to 0x19000
# Let's read all 4-byte values in __DATA and see their range!
data_chunk = buf[0x15000:0x19000]
ptrs = []
for i in range(0, len(data_chunk)-4, 4):
    val = struct.unpack('<I', data_chunk[i:i+4])[0]
    # Check if in 0x30000000 - 0x3f000000
    if 0x30000000 <= val < 0x40000000:
        ptrs.append(val)

print(f"Total ptrs in __DATA: {len(ptrs)}")
text_ptrs = [p for p in ptrs if (p & 0xfff00000) == 0x33200000]
print(f"Pointers in 0x332xxxxx: {len(text_ptrs)}")
if text_ptrs:
    print("Min:", hex(min(text_ptrs)), "Max:", hex(max(text_ptrs)))

data_ptrs = [p for p in ptrs if (p & 0xff000000) == 0x39000000 or (p & 0xff000000) == 0x3a000000]
print(f"DATA pointers: {len(data_ptrs)}")
if data_ptrs:
    print("Min:", hex(min(data_ptrs)), "Max:", hex(max(data_ptrs)))
