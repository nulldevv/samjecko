#!/bin/bash
export THEOS=/path/to/theos
export THEOS_MAKE_PATH=$THEOS/makefiles
cd /path/to/newfeatures-ios6

DEB_FILE=$(ls -t packages/*.deb | head -1)
echo "Deploying: $DEB_FILE"

scp -o HostKeyAlgorithms=+ssh-rsa -o PubkeyAcceptedAlgorithms=+ssh-rsa -i /path/to/your/ssh-key "$DEB_FILE" root@device.example.invalid:/var/root/

ssh -o HostKeyAlgorithms=+ssh-rsa -o PubkeyAcceptedAlgorithms=+ssh-rsa -i /path/to/your/ssh-key root@device.example.invalid "dpkg -i /var/root/$(basename $DEB_FILE)"