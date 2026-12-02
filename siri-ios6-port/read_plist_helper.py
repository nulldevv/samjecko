import sys
import plistlib
import pprint

for arg in sys.argv[1:]:
    print("=== File:", arg)
    try:
        with open(arg, 'rb') as f:
            pprint.pprint(plistlib.load(f))
    except Exception as e:
        print("Error:", e)
