#!/bin/bash
ssh -o HostKeyAlgorithms=+ssh-rsa -o PubkeyAcceptedAlgorithms=+ssh-rsa -i /path/to/your/ssh-key root@device.example.invalid '
echo "Removing old package..."
dpkg --purge com.local.ios6modernfeatures
echo "Removing dylib..."
rm -f /Library/MobileSubstrate/DynamicLibraries/IOS6ModernFeatures.dylib
rm -f /Library/MobileSubstrate/DynamicLibraries/IOS6ModernFeatures.plist
echo "Done."
'