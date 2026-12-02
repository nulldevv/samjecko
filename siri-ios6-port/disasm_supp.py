import subprocess

with open('/tmp/SpringBoard_ipad2', 'rb') as f:
    buf = f.read()

# 0x15b880 in vm = 0x15b880 - 0x1000 in fileoff = 0x15a880
fileoff = 0x15b880 - 0x1000
chunk = buf[fileoff:fileoff + 0x60]
with open('/tmp/supp_chunk.bin', 'wb') as f:
    f.write(chunk)

out = subprocess.check_output(['objdump', '-m', 'arm', '-D', '-b', 'binary', '/tmp/supp_chunk.bin', '-M', 'force-thumb', '--adjust-vma=0x15b880']).decode()
print(out)
