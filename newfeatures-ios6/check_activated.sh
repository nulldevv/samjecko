#!/bin/bash
ssh -o HostKeyAlgorithms=+ssh-rsa -o PubkeyAcceptedAlgorithms=+ssh-rsa -i /path/to/your/ssh-key root@device.example.invalid '
grep -a "ACTIVATED\|activated" /var/log/syslog 2>/dev/null | tail -20
'