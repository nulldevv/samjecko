#!/bin/bash
ssh -o HostKeyAlgorithms=+ssh-rsa -o PubkeyAcceptedAlgorithms=+ssh-rsa -i /path/to/your/ssh-key root@device.example.invalid '
strings /Library/MobileSubstrate/DynamicLibraries/MouseSupport.dylib | grep -i "mouse.*enabled\|pointer.*enabled\|pref\|default" | head -30
'