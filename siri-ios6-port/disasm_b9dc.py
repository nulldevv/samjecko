import subprocess

with open('/tmp/System/Library/PrivateFrameworks/AssistantServices.framework/AssistantServices', 'rb') as f:
    buf = f.read()

# Let's search for the symbol name _AFDictationCapable in LC_DYSYMTAB or find where 0x33ccb9dc maps
# In extract_cache_dylibs.py, target_addr was the image address in the cache.
# Let's check images in cache or find what offset has the instructions
chunk = buf[0xb9dc:0xb9dc+0x40]
with open('/tmp/test_chunk.bin', 'wb') as f:
    f.write(chunk)

out = subprocess.check_output(['objdump', '-m', 'arm', '-D', '-b', 'binary', '/tmp/test_chunk.bin', '-M', 'force-thumb']).decode()
print(out)
