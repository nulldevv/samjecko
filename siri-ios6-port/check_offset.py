f = open('/System/Library/PrivateFrameworks/AssistantServices.framework/AssistantServices', 'rb')
buf = f.read()
f.close()

print "Byte at 0xa498:", [hex(ord(c)) for c in buf[0xa498:0xa498+16]]
f2 = open('/tmp/dictation_is_enabled.bin', 'wb')
f2.write(buf[0xa498:0xa498+128])
f2.close()
print "Saved /tmp/dictation_is_enabled.bin"
