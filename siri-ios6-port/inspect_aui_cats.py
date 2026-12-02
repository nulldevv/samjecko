import struct

with open(r'C:\path\to\siri-ios6-port\AssistantUI.rebased', 'rb') as f:
    buf = f.read()

# __DATA starts at 0x15000 in file
# In inspect_cache_aui.py:
# Sect __objc_catlist : addr=0x39e761b4 sz=0x2c fo=0x9e761b4
# So catlist offset in __DATA is 0x1b4 (0x151b4 in file)
cat_off = 0x151b4
cat_sz = 0x2c
print(f"catlist at 0x{cat_off:x}, sz={cat_sz}")

# Each category entry is a pointer to struct category_t (4 bytes)
num_cats = cat_sz // 4
for i in range(num_cats):
    cat_ptr = struct.unpack('<I', buf[cat_off + i*4 : cat_off + (i+1)*4])[0]
    print(f"\nCategory {i} ptr: 0x{cat_ptr:x}")
    # cat_ptr is a vmaddr in __DATA (>= 0x15000)
    cat_fo = cat_ptr # since __DATA vmaddr == fileoff == 0x15000
    if cat_fo < len(buf):
        name_ptr, cls_ptr, inst_m, cls_m, proto, props = struct.unpack('<6I', buf[cat_fo : cat_fo + 24])
        print(f"  name_ptr: 0x{name_ptr:x}, cls_ptr: 0x{cls_ptr:x}")
        print(f"  inst_m: 0x{inst_m:x}, cls_m: 0x{cls_m:x}")
        # Read name string from __TEXT (fileoff == vmaddr)
        if name_ptr < len(buf):
            name = buf[name_ptr : buf.find(b'\x00', name_ptr)].decode('latin1', errors='ignore')
            print(f"  Category name: {name}")
        # Read instance methods
        if inst_m != 0 and inst_m < len(buf):
            m_flags, m_count = struct.unpack('<II', buf[inst_m : inst_m + 8])
            print(f"  Instance methods count: {m_count}")
            for m_i in range(m_count):
                m_entry = inst_m + 8 + m_i * 12
                sel_ptr, types_ptr, imp_ptr = struct.unpack('<3I', buf[m_entry : m_entry + 12])
                sel_name = buf[sel_ptr : buf.find(b'\x00', sel_ptr)].decode('latin1', errors='ignore')
                print(f"    - {sel_name} (imp: 0x{imp_ptr:x})")
