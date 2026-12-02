with open('/tmp/System/Library/PrivateFrameworks/AssistantServices.framework/AssistantServices', 'rb') as f:
    buf = f.read()

for off in [0x16100, 0x181c0, 0x22290]:
    print(hex(off), buf[off-20:off+40])
