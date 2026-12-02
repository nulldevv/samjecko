import re

with open('/tmp/System/Library/PrivateFrameworks/AssistantServices.framework/AssistantServices', 'rb') as f:
    buf = f.read()

# Search for AFDictation functions/classes
matches = []
for m in re.finditer(b'Dictat', buf):
    start = max(0, m.start() - 20)
    end = min(len(buf), m.end() + 30)
    chunk = buf[start:end]
    # Filter printable
    matches.append(chunk)

print(f"Total matches: {len(matches)}")
for m in matches[:30]:
    print(m)
