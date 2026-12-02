with open('/tmp/SpringBoard_ipad2', 'rb') as f:
    buf = f.read()

import struct

# Method list is around 0x246c04
# Let's search who points to this method list
# In class_ro_t, baseMethods is at offset 20 (or 32)
for i in range(0, len(buf)-4, 4):
    val = struct.unpack('<I', buf[i:i+4])[0]
    # baseMethodList pointing to around 0x246c04?
    if abs(val - 0x246c04) < 0x200:
        print(f"Pointed to by {hex(i)}: val={hex(val)}")
        # Check if i is class_ro_t
        # name is at i+16 or i-4?
        # Let's check name
        for delta in [-20, -16, -12, 0, 16, 20]:
            np = struct.unpack('<I', buf[i+delta:i+delta+4])[0]
            if 0x1000 <= np < 0x213000:
                fo = np - 0x1000
                s = buf[fo:fo+30].split(b'\0')[0]
                if len(s) > 2 and s.isalnum():
                    print(f"  candidate name at delta {delta}: {s.decode('latin1')}")
