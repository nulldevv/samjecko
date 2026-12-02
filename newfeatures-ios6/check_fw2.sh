#!/bin/bash
ssh -o HostKeyAlgorithms=+ssh-rsa -o PubkeyAcceptedAlgorithms=+ssh-rsa -i /path/to/your/ssh-key root@device.example.invalid '
ls -la /System/Library/PrivateFrameworks/MobileWiFi* 2>/dev/null
ls -la /System/Library/PrivateFrameworks/BluetoothManager* 2>/dev/null
'