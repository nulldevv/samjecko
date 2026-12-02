with open(r'C:\path\to\siri-ios6-port\Assistant', 'rb') as f:
    buf = f.read()

import re

# Find all AFUI references
afui_refs = set()
for m in re.finditer(b'AFUI[A-Za-z0-9_]+', buf):
    afui_refs.add(m.group().decode())

print("AFUI references in Assistant.uibundle:")
for r in sorted(afui_refs):
    print(" ", r)

# Find all assistantUI references
aui_refs = set()
for m in re.finditer(b'assistantUI[A-Za-z0-9_]+', buf):
    aui_refs.add(m.group().decode())

print("\nassistantUI references in Assistant.uibundle:")
for r in sorted(aui_refs):
    print(" ", r)
