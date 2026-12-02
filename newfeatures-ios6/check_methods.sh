#!/bin/bash
# Look for method-like strings with colons
strings /path/to/theos/sdks/iPhoneOS6.1.sdk/System/Library/PrivateFrameworks/MobileWiFi.framework/MobileWiFi 2>/dev/null | grep ':' | grep -v 'WiFi:%' | grep -v 'SCPreferences' | grep -v 'http' | head -50