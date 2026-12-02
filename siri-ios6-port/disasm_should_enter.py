import subprocess

with open('/tmp/SpringBoard_ipad2', 'rb') as f:
    buf = f.read()

fileoff = 0x15b8c0 - 0x1000
chunk = buf[fileoff:fileoff + 0x100]
with open('/tmp/should_enter.bin', 'wb') as f:
    f.write(chunk)

out = subprocess.check_output(['objdump', '-m', 'arm', '-D', '-b', 'binary', '/tmp/should_enter.bin', '-M', 'force-thumb', '--adjust-vma=0x15b8c0']).decode()
print(out)
