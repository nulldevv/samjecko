#!/bin/bash
ssh -o HostKeyAlgorithms=+ssh-rsa -o PubkeyAcceptedAlgorithms=+ssh-rsa -i /path/to/your/ssh-key root@device.example.invalid '
ls -la /var/mobile/Library/Logs/CrashReporter/SpringBoard*2026-11-01-12* 2>/dev/null
echo "--- No crash logs for 12:xx = GOOD"
'