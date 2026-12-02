#!/bin/bash
ssh -o HostKeyAlgorithms=+ssh-rsa -o PubkeyAcceptedAlgorithms=+ssh-rsa -i /path/to/your/ssh-key root@device.example.invalid '
ls -la /var/mobile/Library/Logs/CrashReporter/ 2>/dev/null
echo "---"
ls -la /var/log/ 2>/dev/null | grep -i crash
echo "---"
cat /var/log/syslog 2>/dev/null | grep -i "IOS6ModernFeatures" | tail -50
'