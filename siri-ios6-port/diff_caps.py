import plistlib

with open('/tmp/current_ipad_K94AP.plist', 'rb') as f:
    k94 = plistlib.load(f).get('capabilities', {})

with open('/tmp/P106AP.plist', 'rb') as f:
    p106 = plistlib.load(f).get('capabilities', {})

print("=== Present in iPad mini (P106) but missing in iPad 2 (K94) ===")
for k, v in sorted(p106.items()):
    if k not in k94:
        print(f"  + {k}: {v}")

print("\n=== Differences where both have the key ===")
for k in sorted(k94.keys()):
    if k in p106 and k94[k] != p106[k]:
        print(f"  ~ {k}: K94={k94[k]} vs P106={p106[k]}")
