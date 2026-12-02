from __future__ import with_statement
import re

with open('/System/Library/SpringBoardPlugins/Assistant.uibundle/Assistant', 'rb') as f:
    buf = f.read()

for m in re.finditer('AssistantUI', buf):
    start = max(0, m.start() - 20)
    end = min(len(buf), m.end() + 40)
    print "Found AssistantUI:", repr(buf[start:end])
