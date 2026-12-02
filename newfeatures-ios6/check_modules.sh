#!/bin/bash
ssh -o HostKeyAlgorithms=+ssh-rsa -o PubkeyAcceptedAlgorithms=+ssh-rsa -i /path/to/your/ssh-key root@device.example.invalid '
sleep 5
cat /var/log/syslog 2>/dev/null | grep -i "IOS6ModernFeatures\|SpringBoard.*finished\|applicationDidFinishLaunching" | tail -30
echo "---"
ps aux | grep -i spring
'