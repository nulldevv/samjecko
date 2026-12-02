with open('/tmp/SpringBoard_ipad2', 'rb') as f:
    buf = f.read()

import re
import struct

# Search for selector "supportedAndEnabled"
sel = b'supportedAndEnabled\0'
off = buf.find(sel)
print("supportedAndEnabled at:", hex(off))
if off != -1:
    vm = 0x1000 + off # in __TEXT
    print("sel VM:", hex(vm))
    # Search for selref pointing to this vm
    for m in re.finditer(re.escape(struct.pack('<I', vm)), buf):
        print("selref at:", hex(0x1000 + m.start() if m.start() < 0x213000 else 0x214000 + (m.start() - 0x213000)))
