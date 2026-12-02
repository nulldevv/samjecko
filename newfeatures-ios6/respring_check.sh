#!/bin/bash
ssh -o HostKeyAlgorithms=+ssh-rsa -o PubkeyAcceptedAlgorithms=+ssh-rsa -i /path/to/your/ssh-key root@device.example.invalid '
echo "Killing SpringBoard to trigger respring..."
killall SpringBoard
sleep 3
echo "Checking SpringBoard status..."
ps aux | grep -i spring
echo "---"
cat /var/log/syslog 2>/dev/null | grep -i "IOS6ModernFeatures\|safe mode\|ms:error" | tail -20
'