#!/bin/bash
# Look for Objective-C method selectors (colons in strings)
strings /path/to/theos/sdks/iPhoneOS6.1.sdk/System/Library/PrivateFrameworks/MobileWiFi.framework/MobileWiFi 2>/dev/null | grep -E '^[a-zA-Z][a-zA-Z0-9_]*:$' | sort -u | head -50