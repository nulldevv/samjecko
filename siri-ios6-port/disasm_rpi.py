import capstone

with open('/tmp/menu_held.bin', 'rb') as f:
    b = f.read()

cs = capstone.Cs(capstone.CS_ARCH_ARM, capstone.CS_MODE_THUMB)
for i in cs.disasm(b, 0x8e88):
    print(f"{hex(i.address)}: {i.mnemonic} {i.op_str}")
