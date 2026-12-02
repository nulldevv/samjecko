#!/bin/bash
strings /path/to/theos/sdks/iPhoneOS6.1.sdk/System/Library/Extensions/IOHIDFamily.kext/PlugIns/IOHIDLib.plugin/IOHIDLib | grep -i "event\|inject\|post\|send" | head -40