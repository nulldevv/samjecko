#!/bin/bash
ssh -o HostKeyAlgorithms=+ssh-rsa -o PubkeyAcceptedAlgorithms=+ssh-rsa -i /path/to/your/ssh-key root@device.example.invalid '
grep -a "SpringBoard\[885\]" /var/log/syslog 2>/dev/null | grep -i ios6modern | head -30
'