#!/bin/bash
strings /path/to/theos/sdks/iPhoneOS6.1.sdk/System/Library/PrivateFrameworks/UIKit.framework/UIKit | grep -i "simulatetouch\|_simulate\|touchevent\|inject" | head -30