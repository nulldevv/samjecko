#!/bin/bash
ssh -o HostKeyAlgorithms=+ssh-rsa -o PubkeyAcceptedAlgorithms=+ssh-rsa -i /path/to/your/ssh-key root@device.example.invalid '
strings /Library/MobileSubstrate/DynamicLibraries/Veency.dylib | grep -i "SetServerInput\|setserverinput\|serverinput\|enableinput\|disableinput" | head -20
'