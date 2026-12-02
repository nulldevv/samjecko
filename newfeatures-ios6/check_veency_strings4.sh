#!/bin/bash
ssh -o HostKeyAlgorithms=+ssh-rsa -o PubkeyAcceptedAlgorithms=+ssh-rsa -i /path/to/your/ssh-key root@device.example.invalid '
strings /Library/MobileSubstrate/DynamicLibraries/Veency.dylib | grep -i "inject\|postevent\|touchevent\|uikit\|backboard\|iokit\|hidd\|igit\|input.*enabled\|input.*disable" | head -30
'