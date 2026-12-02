#!/bin/bash
ssh -o HostKeyAlgorithms=+ssh-rsa -o PubkeyAcceptedAlgorithms=+ssh-rsa -i /path/to/your/ssh-key root@device.example.invalid '
echo "=== Checking dylib on device ==="
ls -la /Library/MobileSubstrate/DynamicLibraries/IOS6ModernFeatures*
echo "=== Checking UUID ==="
otool -l /Library/MobileSubstrate/DynamicLibraries/IOS6ModernFeatures.dylib 2>/dev/null | grep -A 5 UUID
'