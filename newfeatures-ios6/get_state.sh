#!/bin/bash
ssh -o HostKeyAlgorithms=+ssh-rsa -o PubkeyAcceptedAlgorithms=+ssh-rsa -i /path/to/your/ssh-key root@device.example.invalid '
ps aux | grep -i spring
echo "---"
cat /var/mobile/Library/Logs/CrashReporter/SpringBoard_2026-11-01-111850_sams-iPad.plist
'