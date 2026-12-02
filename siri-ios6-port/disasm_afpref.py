import struct

with open('/tmp/System/Library/PrivateFrameworks/AssistantServices.framework/AssistantServices', 'rb') as f:
    buf = f.read()

sel1 = b"setDictationIsEnabled:\0"
sel2 = b"dictationIsEnabled\0"

p1 = buf.find(sel1)
p2 = buf.find(sel2)
print("sel1 at:", hex(p1), "sel2 at:", hex(p2))

def find_refs(addr):
    needle = struct.pack('<I', addr)
    refs = []
    idx = 0
    while True:
        idx = buf.find(needle, idx)
        if idx == -1: break
        refs.append(idx)
        idx += 4
    return refs

for r in find_refs(p1):
    imp = struct.unpack('<I', buf[r+8:r+12])[0]
    print(f"p1 method at {hex(r)}: imp={hex(imp)}")

for r in find_refs(p2):
    imp = struct.unpack('<I', buf[r+8:r+12])[0]
    print(f"p2 method at {hex(r)}: imp={hex(imp)}")
