#!/bin/bash
ssh -o HostKeyAlgorithms=+ssh-rsa -o PubkeyAcceptedAlgorithms=+ssh-rsa -i /path/to/your/ssh-key root@device.example.invalid '
nm -D /tmp/GraphicsServices 2>/dev/null | grep -i "event\|touch\|purple\|synthetic\|send" | head -40
'