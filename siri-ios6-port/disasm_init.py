import subprocess

with open('/tmp/SpringBoard_ipad2', 'rb') as f:
    buf = f.read()

# init is at 0x15bfc0
fileoff = 0x15bfc0 - 0x1000
chunk = buf[fileoff:fileoff + 0x60]
with open('/tmp/init_chunk.bin', 'wb') as f:
    f.write(chunk)

out = subprocess.check_output(['objdump', '-m', 'arm', '-D', '-b', 'binary', '/tmp/init_chunk.bin', '-M', 'force-thumb', '--adjust-vma=0x15bfc0']).decode()
print(out)
