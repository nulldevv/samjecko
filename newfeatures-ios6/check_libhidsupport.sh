#!/bin/bash
ssh -o HostKeyAlgorithms=+ssh-rsa -o PubkeyAcceptedAlgorithms=+ssh-rsa -i /path/to/your/ssh-key root@device.example.invalid '
strings /usr/local/lib/libhidsupport.dylib | grep -i "event\|touch\|inject\|send\|post" | head -30
'