#!/bin/bash
ssh -o HostKeyAlgorithms=+ssh-rsa -o PubkeyAcceptedAlgorithms=+ssh-rsa -i /path/to/your/ssh-key root@device.example.invalid '
log show --predicate "process == \"SpringBoard\"" --last 1m 2>/dev/null | grep -i ios6modern
'