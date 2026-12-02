with open(r'C:\path\to\siri-ios6-port\AssistantUI.rebased', 'rb') as f:
    buf = f.read()

import struct

# In inspect_cache_aui.py:
# Sect __objc_classlist : addr=0x39e76154 sz=0x60 fo=0x9e76154
# In AssistantUI.rebased, __DATA is at 0x15000, so offset is 0x15154
cls_off = 0x15154
cls_sz = 0x60

print(f"__objc_classlist at 0x{cls_off:x}, sz={cls_sz} ({cls_sz//4} classes):")
for i in range(cls_sz // 4):
    cls_ptr = struct.unpack('<I', buf[cls_off + i*4 : cls_off + (i+1)*4])[0]
    print(f"  class [{i}]: 0x{cls_ptr:x}")
    # Inspect class_t at cls_ptr
    # In AssistantUI.rebased, cls_ptr is an address in __DATA (0x15000 + ...)
    if cls_ptr < len(buf):
        isa, supercls, cache, vtable, ro = struct.unpack('<5I', buf[cls_ptr : cls_ptr + 20])
        print(f"    isa: 0x{isa:x}, super: 0x{supercls:x}, ro: 0x{ro:x}")
        if ro < len(buf):
            flags, inst_start, inst_size, ivar_lyt, name_ptr = struct.unpack('<5I', buf[ro : ro + 20])
            name = buf[name_ptr : buf.find(b'\x00', name_ptr)].decode('latin1', errors='ignore')
            print(f"    class name: {name}")
