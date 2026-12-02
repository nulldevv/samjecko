#!/bin/bash
ssh -o HostKeyAlgorithms=+ssh-rsa -o PubkeyAcceptedAlgorithms=+ssh-rsa -i /path/to/your/ssh-key root@device.example.invalid '
cat /var/log/syslog 2>/dev/null | grep -i "safe mode\|ms:error\|ms:warning\|springboard.*crash\|exception\|signal" | tail -50
'