#!/bin/bash
ssh -o HostKeyAlgorithms=+ssh-rsa -o PubkeyAcceptedAlgorithms=+ssh-rsa -i /path/to/your/ssh-key root@device.example.invalid '
strings /Library/MobileSubstrate/DynamicLibraries/Veency.dylib | grep -i "dlopen\|dlsym\|load.*library\|bundle\|path.*mouse" | head -20
'