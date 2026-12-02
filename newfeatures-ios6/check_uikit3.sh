#!/bin/bash
strings /path/to/theos/sdks/iPhoneOS6.1.sdk/System/Library/Frameworks/UIKit.framework/UIKit | grep -i "sendevent\|touchevent\|uiapplication" | head -20