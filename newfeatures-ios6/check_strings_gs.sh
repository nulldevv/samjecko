#!/bin/bash
ssh -o HostKeyAlgorithms=+ssh-rsa -o PubkeyAcceptedAlgorithms=+ssh-rsa -i /path/to/your/ssh-key root@device.example.invalid '
strings /tmp/GraphicsServices | grep -E "GSEvent|GSSend|GSCreate|GSGet" | sort -u | head -40
'