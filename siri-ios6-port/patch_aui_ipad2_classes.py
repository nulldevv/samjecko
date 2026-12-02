import struct

with open(r'C:\path\to\siri-ios6-port\AssistantUI.rebased', 'rb') as f:
    buf = bytearray(f.read())

# Mapping of iPad mini addresses -> iPad 2 addresses:
replacements = {
    # Superclasses
    0x3afd9b48: 0x3bbea094, # UIViewController
    0x39a3ca18: 0x3bbe9a18, # UIView
    0x39a3e6c4: 0x3bbeb6c4, # UITableViewCell
    0x39a3ccac: 0x3bbe9cac, # UITableView
    0x39a3d814: 0x3bbea814, # UILabel
    0x39a3d60c: 0x3bbea60c, # UITextView
    0x3995c070: 0x3bb09070, # CALayer
    
    # Metaclass superclasses
    # On iPad mini: UIViewController meta was 0x3afd9b20 -> iPad 2: 0x3bbea06c
    # UIView meta was 0x39a3c9f0 -> iPad 2: 0x3bbe99f0
    # UITableViewCell meta was 0x39a3e6d8 -> iPad 2: 0x3bbeb6d8
    # UITableView meta was 0x39a3ccc0 -> iPad 2: 0x3bbe9cc0
    # UILabel meta was 0x39a3d828 -> iPad 2: 0x3bbea828
    # UITextView meta was 0x39a3d620 -> iPad 2: 0x3bbea620
    # CALayer meta was 0x3995c084 -> iPad 2: 0x3bb09084
    0x3afd9b20: 0x3bbea06c,
    0x39a3c9f0: 0x3bbe99f0,
    0x39a3e6d8: 0x3bbeb6d8,
    0x39a3ccc0: 0x3bbe9cc0,
    0x39a3d828: 0x3bbea828,
    0x39a3d620: 0x3bbea620,
    0x3995c084: 0x3bb09084,

    # Category target classes
    0x3977c808: 0x3b929808, # NSBundle
    0x39680bd4: 0x3b82dbd4, # NSArray
    0x39680d14: 0x3b82dd14, # NSDate
    0x39a3df80: 0x3bbe98b0, # UIImage
    0x39a3c824: 0x3bbeafd0, # UIColor
    0x3ab66d5c: 0x3b82e214, # NSTimeZone
    0x3ab670cc: 0x3cd0ffdc, # SALocalSearchBusiness2
    0x3ab66fdc: 0x3cd0de44, # SALocalSearchMapItem
    0x3ab6739c: 0x3cd0debc, # SALocalSearchReview
    0x3ab65de4: 0x3cd0de44, # SALocalSearchLocation -> MapItem
}

total_replaced = 0
for old_addr, new_addr in replacements.items():
    old_b = struct.pack('<I', old_addr)
    new_b = struct.pack('<I', new_addr)
    # Search in __DATA (0x15000 .. 0x19000)
    idx = 0x15000
    count = 0
    while idx < 0x19000:
        if buf[idx:idx+4] == old_b:
            buf[idx:idx+4] = new_b
            count += 1
            total_replaced += 1
        idx += 4
    print(f"Replaced {hex(old_addr)} -> {hex(new_addr)}: {count} times")

print(f"Total pointers replaced: {total_replaced}")

out_path = r"C:\path\to\siri-ios6-port\AssistantUI.final"
with open(out_path, 'wb') as f:
    f.write(buf)

print(f"Saved {out_path}!")
