with open('/tmp/SpringBoard_ipad2', 'rb') as f:
    buf = f.read()

import struct

# Search method lists for imp 0x187fa5 (or 0x187fa4)
target_imp = 0x187fa5
for i in range(0, len(buf)-4, 4):
    val = struct.unpack('<I', buf[i:i+4])[0]
    if val == target_imp:
        # Check method_t struct: name(4), types(4), imp(4)
        name_ptr = struct.unpack('<I', buf[i-8:i-4])[0]
        # print string at name_ptr
        if name_ptr >= 0x1000 and name_ptr - 0x1000 < len(buf):
            fo = name_ptr - 0x1000
            end = buf.find(b'\0', fo)
            print(f"Method at {hex(i-8)}: {buf[fo:end].decode('latin1', 'ignore')}")
