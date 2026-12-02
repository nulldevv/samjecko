#!/bin/bash
ssh -o HostKeyAlgorithms=+ssh-rsa -o PubkeyAcceptedAlgorithms=+ssh-rsa -i /path/to/your/ssh-key root@device.example.invalid '
ls -la /var/mobile/Library/Logs/CrashReporter/SpringBoard*2026-11-01* | tail -5
echo "---"
cat /var/mobile/Library/Logs/CrashReporter/SpringBoard_2026-11-01-1152* 2>/dev/null | head -100
'