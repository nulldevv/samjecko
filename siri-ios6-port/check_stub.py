import struct

with open('/tmp/SpringBoard_ipad2', 'rb') as f:
    buf = f.read()

# Check what 0x213b48 is (it's a stub or import in __la_symbol_ptr or stub_helper)
vm = 0x213b48
# Let's check Mach-O lazy symbol pointers or disasm at 0x213b48
print("0x213b48 bytes:", buf[vm-0x1000:vm-0x1000+16].hex())
