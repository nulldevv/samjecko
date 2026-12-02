#!/bin/bash
strings /path/to/theos/sdks/iPhoneOS6.1.sdk/System/Library/PrivateFrameworks/GraphicsServices.framework/GraphicsServices | grep -i touch | head -20