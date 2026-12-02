import re

with open('/tmp/Preferences_ipad2', 'rb') as f:
    buf = f.read()

for m in re.finditer(b'ictat', buf):
    start = max(0, m.start() - 20)
    end = min(len(buf), m.end() + 40)
    print("Match at", hex(m.start()), buf[start:end])
