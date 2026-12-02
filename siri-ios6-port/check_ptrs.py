import struct
from collections import Counter

with open('/tmp/System/Library/PrivateFrameworks/AssistantUI.framework/AssistantUI', 'rb') as f:
    buf = f.read()

data_chunk = buf[0x15000:0x19000]
high_bytes = Counter()
for i in range(0, len(data_chunk)-4, 4):
    val = struct.unpack('<I', data_chunk[i:i+4])[0]
    high_bytes[val >> 24] += 1

for k, count in sorted(high_bytes.items()):
    if count > 5:
        print(f"High byte 0x{k:02x}000000: {count}")
        # Find min/max for this high byte
        subset = [struct.unpack('<I', data_chunk[i:i+4])[0] for i in range(0, len(data_chunk)-4, 4) if (struct.unpack('<I', data_chunk[i:i+4])[0] >> 24) == k]
        print(f"   Range: [{hex(min(subset))}, {hex(max(subset))}]")
