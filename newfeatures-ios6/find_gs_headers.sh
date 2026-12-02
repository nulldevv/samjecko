#!/bin/bash
find /path/to/theos/sdks/iPhoneOS6.1.sdk -name "GraphicsServices.h" -o -name "GS*.h" 2>/dev/null | head -20