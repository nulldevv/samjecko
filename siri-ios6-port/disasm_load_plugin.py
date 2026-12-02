import subprocess

with open('/tmp/SpringBoard_ipad2', 'rb') as f:
    buf = f.read()

# _loadPlugin is at 0x15c480
fileoff = 0x15c480 - 0x1000
chunk = buf[fileoff:fileoff + 0xb0]
with open('/tmp/load_plugin.bin', 'wb') as f:
    f.write(chunk)

out = subprocess.check_output(['objdump', '-m', 'arm', '-D', '-b', 'binary', '/tmp/load_plugin.bin', '-M', 'force-thumb', '--adjust-vma=0x15c480']).decode()
print(out)
