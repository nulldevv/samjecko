#!/bin/bash
ssh -o HostKeyAlgorithms=+ssh-rsa -o PubkeyAcceptedAlgorithms=+ssh-rsa -i /path/to/your/ssh-key root@device.example.invalid '
echo "=== Shared preferences file ==="
cat /var/mobile/Library/Preferences/com.local.ios6modernfeatures.plist 2>/dev/null
echo "=== PreferenceBundle installed ==="
ls -la /Library/PreferenceBundles/IOS6ModernFeaturesPrefs.bundle/ 2>/dev/null | head -20
echo "=== PreferenceLoader entry ==="
cat /Library/PreferenceLoader/Preferences/IOS6ModernFeatures.plist 2>/dev/null
'