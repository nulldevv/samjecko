import plistlib
import pprint

with open('/tmp/current_ipad_K94AP.plist', 'rb') as f:
    pl = plistlib.load(f)

caps = pl.get('capabilities', {})
for k in sorted(caps.keys()):
    if any(x in k.lower() for x in ['siri', 'assist', 'dictat', 'voice', '720p', '1080p']):
        print(f"  {k}: {caps[k]}")
