#!/bin/bash
ssh -o HostKeyAlgorithms=+ssh-rsa -o PubkeyAcceptedAlgorithms=+ssh-rsa -i /path/to/your/ssh-key root@device.example.invalid '
grep -a "Module count\|Module flashlight\|Module test\|Module wifi\|Module bluetooth\|Activated module\|Module preference changed" /var/log/syslog 2>/dev/null | tail -30
'