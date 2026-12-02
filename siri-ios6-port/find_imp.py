with open('/tmp/System/Library/PrivateFrameworks/AssistantServices.framework/AssistantServices', 'rb') as f:
    buf = f.read()
target = bytes.fromhex("b0 b5 40 f2 0c 30 02 af")
idx = buf.find(target)
print("Found target at:", hex(idx))
if idx != -1:
    with open('/tmp/real_imp1.bin', 'wb') as f:
        f.write(buf[idx:idx+120])
