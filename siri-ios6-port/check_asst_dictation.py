import re
import struct

with open(r'C:\path\to\siri-ios6-port\extracted\System\Library\PrivateFrameworks\AssistantServices.framework\AssistantServices', 'rb') as f:
    buf = f.read()

# Search for AFDictation or Dictation
for m in re.finditer(b'Dictat', buf):
    start = max(0, m.start() - 20)
    end = min(len(buf), m.end() + 30)
    print("Match at", hex(m.start()), buf[start:end])
