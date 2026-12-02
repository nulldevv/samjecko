with open('/tmp/System/Library/PrivateFrameworks/AssistantServices.framework/AssistantServices', 'rb') as f:
    buf = f.read()

# Search for "dictation" or "Dictation"
import re
for m in re.finditer(b'dictation\0', buf):
    print("Match dictation at:", hex(m.start()))

for m in re.finditer(b'DictationCapability', buf):
    print("Match DictationCapability at:", hex(m.start()))

for m in re.finditer(b'kGSDictationCapability', buf):
    print("Match kGSDictationCapability at:", hex(m.start()))
