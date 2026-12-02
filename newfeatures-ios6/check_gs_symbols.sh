#!/bin/bash
ssh -o HostKeyAlgorithms=+ssh-rsa -o PubkeyAcceptedAlgorithms=+ssh-rsa -i /path/to/your/ssh-key root@device.example.invalid '
nm -D /System/Library/PrivateFrameworks/GraphicsServices.framework/GraphicsServices 2>/dev/null | grep -i "event\|touch\|purple\|synthetic" | head -30
'