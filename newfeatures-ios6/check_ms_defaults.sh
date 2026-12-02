#!/bin/bash
ssh -o HostKeyAlgorithms=+ssh-rsa -o PubkeyAcceptedAlgorithms=+ssh-rsa -i /path/to/your/ssh-key root@device.example.invalid '
defaults read jp.ashikase.mousesupport 2>/dev/null || echo "Domain not found or empty"
defaults -currentHost read jp.ashikase.mousesupport 2>/dev/null || echo "CurrentHost none"
'