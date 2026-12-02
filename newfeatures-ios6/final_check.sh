#!/bin/bash
ssh -o HostKeyAlgorithms=+ssh-rsa -o PubkeyAcceptedAlgorithms=+ssh-rsa -i /path/to/your/ssh-key root@device.example.invalid '
echo "=== Recent IOS6ModernFeatures logs ==="
cat /var/log/syslog 2>/dev/null | grep -i "IOS6ModernFeatures" | tail -30
echo "=== SpringBoard uptime ==="
ps aux | grep SpringBoard | grep -v grep
'