import re
import struct

with open('/tmp/System/Library/PrivateFrameworks/AssistantServices.framework/AssistantServices', 'rb') as f:
    buf = f.read()

# Let's search for AFPreferences methods
for m in re.finditer(b'AFPreferences', buf):
    off = m.start()
    print("AFPreferences at", hex(off), buf[off:off+40])

# Search for AFDictationCapable
for m in re.finditer(b'DictationCapable', buf):
    off = m.start()
    print("DictationCapable at", hex(off), buf[off-20:off+40])

# Search for DictationRestricted
for m in re.finditer(b'DictationRestricted', buf):
    off = m.start()
    print("DictationRestricted at", hex(off), buf[off-20:off+40])
