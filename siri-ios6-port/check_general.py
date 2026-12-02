import plistlib

with open('/tmp/General_iphone.plist', 'rb') as f:
    pl_iph = plistlib.load(f)

with open('/tmp/General_ipad.plist', 'rb') as f:
    pl_ipad = plistlib.load(f)

print("iPhone General items:")
for item in pl_iph.get('items', []):
    print(" ", item.get('label'), item.get('id'), item.get('bundle'), item.get('requiredCapabilities'))

print("\niPad General items:")
for item in pl_ipad.get('items', []):
    print(" ", item.get('label'), item.get('id'), item.get('bundle'), item.get('requiredCapabilities'))
