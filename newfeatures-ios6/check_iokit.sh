#!/bin/bash
ssh -o HostKeyAlgorithms=+ssh-rsa -o PubkeyAcceptedAlgorithms=+ssh-rsa -i /path/to/your/ssh-key root@device.example.invalid '
strings /System/Library/Frameworks/IOKit.framework/IOKit | grep -i "hid\|event\|touch" | head -30
'