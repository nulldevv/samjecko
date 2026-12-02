#!/bin/bash
set -e
PROJ="lynxie-ios6"
DEVICE_IP="${1:?Supply your device IP}"
export THEOS="${THEOS:?Set THEOS to your toolchain installation}"
export PATH=$THEOS/toolchain/linux/iphone/bin:$THEOS/bin:$PATH

cd "$(dirname "$0")/.."
APP_NAME=$(grep -E '^APPLICATION_NAME\s*:=' Makefile | awk '{print $3}')
PKG_ID=$(grep -E '^Package:' control | awk '{print $2}' | tr -d '\r')
PKG_VER=$(grep -E '^Version:' control | awk '{print $2}' | tr -d '\r')

echo "=== Building $APP_NAME ==="
make -j4 stage

STAGE_TMP="/tmp/pkg_${APP_NAME}"
rm -rf "$STAGE_TMP"
cp -a .theos/_ "$STAGE_TMP"
mkdir -p "$STAGE_TMP/DEBIAN"
tr -d '\r' < control > "$STAGE_TMP/DEBIAN/control"
echo "" >> "$STAGE_TMP/DEBIAN/control"

cat > "$STAGE_TMP/DEBIAN/postinst" << EOF
#!/bin/sh
[ "\$1" = configure ] || exit 0
chown -R root:wheel /Applications/${APP_NAME}.app 2>/dev/null || true
chmod -R 0755 /Applications/${APP_NAME}.app 2>/dev/null || true
su mobile -c /usr/bin/uicache 2>/dev/null || /usr/bin/uicache 2>/dev/null || true
exit 0
EOF

cat > "$STAGE_TMP/DEBIAN/postrm" << EOF
#!/bin/sh
[ "\$1" = remove ] || exit 0
su mobile -c /usr/bin/uicache 2>/dev/null || /usr/bin/uicache 2>/dev/null || true
exit 0
EOF

chmod -R 0755 "$STAGE_TMP"
chmod 0644 "$STAGE_TMP/DEBIAN/control"

mkdir -p packages
DEB_OUT="packages/${PKG_ID}_${PKG_VER}_iphoneos-arm.deb"
dpkg-deb -Zgzip -b "$STAGE_TMP" "$DEB_OUT"

echo "=== Deploying $DEB_OUT to iPhone ($DEVICE_IP) ==="
scp "$DEB_OUT" root@$DEVICE_IP:/tmp/${APP_NAME}.deb
ssh root@$DEVICE_IP "killall -9 $APP_NAME 2>/dev/null || true; dpkg -i /tmp/${APP_NAME}.deb"
echo "=== Done! $APP_NAME successfully deployed. ==="
