import struct

with open(r'C:\path\to\siri-ios6-port\dyld_shared_cache_armv7', 'rb') as f:
    hdr = f.read(256)

    magic = hdr[:16].split(b'\x00')[0].decode()
    print(f"Magic: {magic}")
    mappingOffset, mappingCount, imagesOffset, imagesCount = struct.unpack('<4I', hdr[16:32])
    print(f"mappingOffset: {hex(mappingOffset)}, mappingCount: {mappingCount}")
    print(f"imagesOffset: {hex(imagesOffset)}, imagesCount: {imagesCount}")

    f.seek(mappingOffset)
    for i in range(mappingCount):
        sf = f.read(32)
        sf_addr, sf_size, sf_fileoff, sf_maxprot, sf_initprot = struct.unpack('<QQQII', sf)
        print(f"Mapping {i}: addr={hex(sf_addr)} sz={hex(sf_size)} fileoff={hex(sf_fileoff)} prot={sf_initprot}")

    # Check slide info
    f.seek(mappingOffset + mappingCount * 32)
    # Check fields after images
