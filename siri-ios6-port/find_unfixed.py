with open(r'C:\path\to\siri-ios6-port\AssistantUI.rebased', 'rb') as f:
    buf = f.read()

import struct

# Check __TEXT (0x0 .. 0x15000) and __DATA (0x15000 .. 0x19000)
unfixed_text = []
unfixed_data = []

for i in range(0, 0x19000, 4):
    val = struct.unpack('<I', buf[i:i+4])[0]
    if 0x33cdd000 <= val < 0x33cf2000:
        unfixed_text.append((i, hex(val)))
    elif 0x39e76000 <= val < 0x39e7a000:
        unfixed_data.append((i, hex(val)))

print(f"Unfixed TEXT ptrs: {len(unfixed_text)}")
for off, v in unfixed_text[:10]:
    print(f"  off {hex(off)}: {v}")

print(f"Unfixed DATA ptrs: {len(unfixed_data)}")
for off, v in unfixed_data[:10]:
    print(f"  off {hex(off)}: {v}")
