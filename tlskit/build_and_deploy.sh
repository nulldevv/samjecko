#!/bin/bash
# build_and_deploy.sh <project-dir>
set -e
PROJ="$1"
export THEOS="${THEOS:?Set THEOS}"
export PATH=$THEOS/toolchain/linux/iphone/bin:$THEOS/bin:$PATH

cd "${IOS_PROJECTS_DIR:?Set IOS_PROJECTS_DIR}/$PROJ"
APP_NAME=$(grep -E '^APPLICATION_NAME\s*:=' Makefile | awk '{print $3}')
PKG_ID=$(grep -E '^Package:' control | awk '{print $2}' | tr -d '\r')
PKG_VER=$(grep -E '^Version:' control | awk '{print $2}' | tr -d '\r')

if [ -f "tools/gen_assets.py" ] && [ "$PROJ" != "timetable-ios6" ]; then
    echo "=== Generating icon & launch assets for $PROJ ==="
    python3 tools/gen_assets.py Resources
fi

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

mkdir -p packages ${IOS_PROJECTS_DIR:?Set IOS_PROJECTS_DIR}/packages
DEB_OUT="packages/${PKG_ID}_${PKG_VER}_iphoneos-arm.deb"
dpkg-deb -Zgzip -b "$STAGE_TMP" "$DEB_OUT"
cp -f "$DEB_OUT" ${IOS_PROJECTS_DIR:?Set IOS_PROJECTS_DIR}/packages/

echo "=== Deploying $DEB_OUT to iPhone 4S (${IOS_TEST_DEVICE:?Set IOS_TEST_DEVICE}) ==="
scp "$DEB_OUT" ${IOS_TEST_DEVICE:?Set IOS_TEST_DEVICE}:/tmp/${APP_NAME}.deb
ssh ${IOS_TEST_DEVICE:?Set IOS_TEST_DEVICE} "killall -9 $APP_NAME 2>/dev/null || true; dpkg -i /tmp/${APP_NAME}.deb"
