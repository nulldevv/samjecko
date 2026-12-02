#!/bin/bash
ssh -o HostKeyAlgorithms=+ssh-rsa -o PubkeyAcceptedAlgorithms=+ssh-rsa -i /path/to/your/ssh-key root@device.example.invalid '
echo "=== Checking MobileWiFi framework ==="
ls -la /System/Library/PrivateFrameworks/MobileWiFi.framework/ 2>/dev/null | head -10
echo "=== Checking BluetoothManager framework ==="
ls -la /System/Library/PrivateFrameworks/BluetoothManager.framework/ 2>/dev/null | head -10
echo "=== Testing Bluetooth toggle via ModuleManager ==="
# We cannot easily test from command line, but we can check if the class exists
cycript -p SpringBoard -e "NSClassFromString(@\"BluetoothManager\")" 2>/dev/null || echo "cycript not available"
'