with open('/tmp/SpringBoard_ipad2', 'rb') as f:
    buf = f.read()

import struct
import subprocess

def vm_to_file(vm):
    if 0x1000 <= vm < 0x214000:
        return vm - 0x1000
    if 0x214000 <= vm < 0x271000:
        return 0x213000 + (vm - 0x214000)
    return None

def file_to_vm(fo):
    if fo < 0x213000:
        return fo + 0x1000
    return fo - 0x213000 + 0x214000

# Search for method "hasCapability:"
# Find selector "hasCapability:"
sel = b'hasCapability:\0'
fo = buf.find(sel)
sel_vm = file_to_vm(fo)
print("hasCapability sel VM:", hex(sel_vm))

# Find references in method lists
for m in range(0, len(buf)-4, 4):
    if struct.unpack('<I', buf[m:m+4])[0] == sel_vm:
        # Check if next or next-next is IMP
        imp = struct.unpack('<I', buf[m+8:m+12])[0]
        if 0x1000 <= imp < 0x213000:
            print(f"Found hasCapability: IMP at {hex(imp)}")
            chunk_fo = vm_to_file(imp & ~1)
            chunk = buf[chunk_fo:chunk_fo+0x80]
            with open('/tmp/hascap.bin', 'wb') as cf:
                cf.write(chunk)
            out = subprocess.check_output(['objdump', '-m', 'arm', '-D', '-b', 'binary', '/tmp/hascap.bin', '-M', 'force-thumb', f'--adjust-vma={imp & ~1}']).decode()
            print(out)
