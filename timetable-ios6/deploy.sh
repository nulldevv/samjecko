#!/bin/bash
set -e

IPAD_HOST="${1:?Supply the device IP as the first argument}"
SSH_KEY="$HOME/.ssh/id_rsa_ios6_agent"

DEB_FILE=$(ls -t packages/*.deb 2>/dev/null | head -1)
if [ -z "$DEB_FILE" ]; then
    echo "No .deb package found in packages/. Run make package first."
    exit 1
fi

echo "Deploying $DEB_FILE to root@$IPAD_HOST..."
scp -o HostKeyAlgorithms=+ssh-rsa -o PubkeyAcceptedAlgorithms=+ssh-rsa -i "$SSH_KEY" "$DEB_FILE" "root@$IPAD_HOST:/var/root/"
ssh -o HostKeyAlgorithms=+ssh-rsa -o PubkeyAcceptedAlgorithms=+ssh-rsa -i "$SSH_KEY" "root@$IPAD_HOST" "dpkg -i /var/root/$(basename "$DEB_FILE") && uicache"
echo "Done! TimeTable installed."
