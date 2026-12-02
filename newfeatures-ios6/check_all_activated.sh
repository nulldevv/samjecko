#!/bin/bash
ssh -o HostKeyAlgorithms=+ssh-rsa -o PubkeyAcceptedAlgorithms=+ssh-rsa -i /path/to/your/ssh-key root@device.example.invalid '
grep -a "ACTIVATED\|activated\|IOS6ModernFeatures" /var/log/syslog 2>/dev/null | grep -v "Registered module\|Tweak loading\|ModuleManager initializing" | head -30
'