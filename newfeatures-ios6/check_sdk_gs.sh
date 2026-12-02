#!/bin/bash
strings /path/to/theos/sdks/iPhoneOS6.1.sdk/System/Library/PrivateFrameworks/GraphicsServices.framework/GraphicsServices | grep -E "GSEvent|GSSend|GSCreate|GSGet" | sort -u | head -40