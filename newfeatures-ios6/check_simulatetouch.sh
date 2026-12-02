#!/bin/bash
strings /path/to/theos/sdks/iPhoneOS6.1.sdk/System/Library/Frameworks/UIKit.framework/UIKit | grep -i "simulatetouch" -A2 -B2