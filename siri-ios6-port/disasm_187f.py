import subprocess

with open('/tmp/SpringBoard_ipad2', 'rb') as f:
    buf = f.read()

# Disassemble 0x187f50 to 0x188050
fileoff = 0x187f50 - 0x1000
chunk = buf[fileoff:fileoff + 0x100]
with open('/tmp/chunk_187f.bin', 'wb') as f:
    f.write(chunk)

out = subprocess.check_output(['objdump', '-m', 'arm', '-D', '-b', 'binary', '/tmp/chunk_187f.bin', '-M', 'force-thumb', '--adjust-vma=0x187f50']).decode()
print(out)
