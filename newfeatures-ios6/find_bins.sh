#!/bin/bash
ssh -o HostKeyAlgorithms=+ssh-rsa -o PubkeyAcceptedAlgorithms=+ssh-rsa -i /path/to/your/ssh-key root@device.example.invalid '
find /System/Library/PrivateFrameworks/MobileWiFi.framework -name "MobileWiFi" -o -name "*.dylib" -o -name "*.so" 2>/dev/null
find /System/Library/PrivateFrameworks/BluetoothManager.framework -name "BluetoothManager" -o -name "*.dylib" -o -name "*.so" 2>/dev/null
'