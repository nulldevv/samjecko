import plistlib

path = '/var/mobile/Library/Preferences/com.apple.assistant.support.plist'
try:
    d = plistlib.readPlist(path)
except Exception:
    d = {}

d['Assistant Enabled'] = True
d['Dictation Enabled'] = True
d['Session Language'] = 'en-US'
d['Assistant Language'] = 'en-US'

plistlib.writePlist(d, path)
print "Updated plist:", d
