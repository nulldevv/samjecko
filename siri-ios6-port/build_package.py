import os
import shutil
import tarfile
import io
import time
import struct
import subprocess

ROOT_DIR = r"C:\path\to\siri-ios6-port"
MINI_DIR = os.path.join(ROOT_DIR, r"ipad_mini_files\BrightonMaps10B329.P106OS\System\Library")
IPHONE_DIR = os.path.join(ROOT_DIR, r"iphone_files\System\Library")
RECOG_TAR = os.path.join(ROOT_DIR, "recognition.tar.gz")
K94_PATCHED = os.path.join(ROOT_DIR, "K94AP_patched.plist")
SAOBJECTS_DIR = os.path.join(ROOT_DIR, "SAObjects.framework")
EXTRACTED_DIR = os.path.join(ROOT_DIR, "extracted")
OUT_DIR = os.path.join(ROOT_DIR, "deb_stage")
DEB_FILE = os.path.join(ROOT_DIR, "com.ios6.siriipad2_1.0.3_iphoneos-arm.deb")

print("Cleaning output dir...")
if os.path.exists(OUT_DIR):
    shutil.rmtree(OUT_DIR)
os.makedirs(OUT_DIR)

# 1. Create DEBIAN folder and scripts
debian_dir = os.path.join(OUT_DIR, "DEBIAN")
os.makedirs(debian_dir)

control_content = """Package: com.ios6.siriipad2
Name: Siri for iPad 2 (iOS 6)
Version: 1.0.6
Architecture: iphoneos-arm
Description: Native Siri and Dictation port for iPad 2 on iOS 6.1.3 with iPad popover UI.
Maintainer: Developer
Author: Developer
Section: Tweaks
Depends: mobilesubstrate, firmware (>= 6.0), firmware (<< 7.0)
"""
with open(os.path.join(debian_dir, "control"), "w", newline="\n", encoding="utf-8") as f:
    f.write(control_content)

postinst_content = """#!/bin/bash
set -e

K94="/System/Library/CoreServices/SpringBoard.app/K94AP.plist"
if [ -f "$K94" ] && [ ! -f "${K94}.orig-siri" ]; then
    cp -p "$K94" "${K94}.orig-siri"
fi

if [ -f "/System/Library/CoreServices/SpringBoard.app/K94AP_siri.plist" ]; then
    cp -f "/System/Library/CoreServices/SpringBoard.app/K94AP_siri.plist" "$K94"
    chmod 644 "$K94"
    chown root:wheel "$K94"
fi

chmod -R 755 /System/Library/PrivateFrameworks/SAObjects.framework 2>/dev/null || true
chown -R root:wheel /System/Library/PrivateFrameworks/SAObjects.framework 2>/dev/null || true

chmod 755 /System/Library/PrivateFrameworks/AssistantServices.framework/AssistantServices 2>/dev/null || true
chmod 755 /System/Library/PrivateFrameworks/AssistantServices.framework/assistant* 2>/dev/null || true
chmod 755 /System/Library/PrivateFrameworks/AssistantUI.framework/AssistantUI 2>/dev/null || true
chmod 755 /usr/lib/libAWDProtobufSiri.dylib 2>/dev/null || true

chmod 644 /Applications/Preferences.app/*Assistant*.plist 2>/dev/null || true
chown root:admin /Applications/Preferences.app/*Assistant*.plist 2>/dev/null || true

chmod 755 /System/Library/SpringBoardPlugins/Assistant.uibundle/Assistant 2>/dev/null || true
chmod 755 /System/Library/PreferenceBundles/Assistant.bundle/Assistant 2>/dev/null || true
chmod 755 /System/Library/UserEventPlugins/AssistantUEA.plugin/AssistantUEA 2>/dev/null || true
chmod 644 /System/Library/LaunchDaemons/com.apple.assistant*.plist 2>/dev/null || true

launchctl unload /System/Library/LaunchDaemons/com.apple.assistantd.plist 2>/dev/null || true
launchctl unload /System/Library/LaunchDaemons/com.apple.assistant_service.plist 2>/dev/null || true
launchctl load -w /System/Library/LaunchDaemons/com.apple.assistantd.plist 2>/dev/null || true
launchctl load -w /System/Library/LaunchDaemons/com.apple.assistant_service.plist 2>/dev/null || true

killall -9 Preferences 2>/dev/null || true
killall SpringBoard 2>/dev/null || true
exit 0
"""
with open(os.path.join(debian_dir, "postinst"), "w", newline="\n", encoding="utf-8") as f:
    f.write(postinst_content)

prerm_content = """#!/bin/bash

launchctl unload /System/Library/LaunchDaemons/com.apple.assistantd.plist 2>/dev/null || true
launchctl unload /System/Library/LaunchDaemons/com.apple.assistant_service.plist 2>/dev/null || true

K94="/System/Library/CoreServices/SpringBoard.app/K94AP.plist"
if [ -f "${K94}.orig-siri" ]; then
    mv -f "${K94}.orig-siri" "$K94"
fi

rm -f /Applications/Preferences.app/5.0~*Assistant*.plist 2>/dev/null || true
rm -rf /System/Library/PrivateFrameworks/SAObjects.framework 2>/dev/null || true
rm -f /System/Library/PrivateFrameworks/AssistantServices.framework/AssistantServices 2>/dev/null || true
rm -f /System/Library/PrivateFrameworks/AssistantUI.framework/AssistantUI 2>/dev/null || true
rm -f /usr/lib/libAWDProtobufSiri.dylib 2>/dev/null || true

killall -9 Preferences 2>/dev/null || true
killall SpringBoard 2>/dev/null || true
exit 0
"""
with open(os.path.join(debian_dir, "prerm"), "w", newline="\n", encoding="utf-8") as f:
    f.write(prerm_content)

# 2. Copy System/Library from iPad mini files
dest_sys_lib = os.path.join(OUT_DIR, "System", "Library")
print("Copying iPad mini files to System/Library...")
shutil.copytree(MINI_DIR, dest_sys_lib)

# 3. Add SAObjects.framework
if os.path.exists(SAOBJECTS_DIR):
    print("Adding SAObjects.framework base...")
    dest_sao = os.path.join(dest_sys_lib, "PrivateFrameworks", "SAObjects.framework")
    shutil.copytree(SAOBJECTS_DIR, dest_sao)

# 4. Add extracted dylibs from shared cache
print("Adding extracted shared cache binaries...")
# SAObjects
sao_bin = os.path.join(EXTRACTED_DIR, "System", "Library", "PrivateFrameworks", "SAObjects.framework", "SAObjects")
if os.path.exists(sao_bin):
    dest_sao_bin = os.path.join(dest_sys_lib, "PrivateFrameworks", "SAObjects.framework", "SAObjects")
    os.makedirs(os.path.dirname(dest_sao_bin), exist_ok=True)
    shutil.copy2(sao_bin, dest_sao_bin)
    print("  Added SAObjects binary")

# AssistantServices
as_bin = os.path.join(EXTRACTED_DIR, "System", "Library", "PrivateFrameworks", "AssistantServices.framework", "AssistantServices")
if os.path.exists(as_bin):
    dest_as_bin = os.path.join(dest_sys_lib, "PrivateFrameworks", "AssistantServices.framework", "AssistantServices")
    os.makedirs(os.path.dirname(dest_as_bin), exist_ok=True)
    shutil.copy2(as_bin, dest_as_bin)
    print("  Added AssistantServices binary")

# AssistantUI
aui_bin = os.path.join(EXTRACTED_DIR, "System", "Library", "PrivateFrameworks", "AssistantUI.framework", "AssistantUI")
if False and os.path.exists(aui_bin):
    dest_aui_bin = os.path.join(dest_sys_lib, "PrivateFrameworks", "AssistantUI.framework", "AssistantUI")
    os.makedirs(os.path.dirname(dest_aui_bin), exist_ok=True)
    shutil.copy2(aui_bin, dest_aui_bin)
    print("  Added AssistantUI binary")

# libAWDProtobufSiri.dylib
awd_bin = os.path.join(EXTRACTED_DIR, "usr", "lib", "libAWDProtobufSiri.dylib")
if os.path.exists(awd_bin):
    dest_awd = os.path.join(OUT_DIR, "usr", "lib")
    os.makedirs(dest_awd, exist_ok=True)
    shutil.copy2(awd_bin, os.path.join(dest_awd, "libAWDProtobufSiri.dylib"))
    print("  Added libAWDProtobufSiri.dylib")

# 5. Add Preferences.app Assistant plists
pref_app_dir = os.path.join(OUT_DIR, "Applications", "Preferences.app")
os.makedirs(pref_app_dir, exist_ok=True)
for pfile in ["5.0~General Assistant.plist", "5.0~Passcode Lock Assistant.plist", "5.0~Restrictions-Assistant.plist"]:
    src_pf = os.path.join(ROOT_DIR, pfile)
    if os.path.exists(src_pf):
        print(f"Adding {pfile} to Preferences.app...")
        shutil.copy2(src_pf, os.path.join(pref_app_dir, pfile))

# 6. Add analyzer LaunchDaemon from iPhone 4S if missing
analyzer_plist = os.path.join(IPHONE_DIR, "LaunchDaemons", "com.apple.assistant.analyzer.plist")
if os.path.exists(analyzer_plist):
    dest_ld = os.path.join(dest_sys_lib, "LaunchDaemons")
    os.makedirs(dest_ld, exist_ok=True)
    shutil.copy2(analyzer_plist, os.path.join(dest_ld, "com.apple.assistant.analyzer.plist"))

# 7. Extract RecognitionResources from recognition.tar.gz into VoiceServices.framework
vs_dir = os.path.join(dest_sys_lib, "PrivateFrameworks", "VoiceServices.framework")
os.makedirs(vs_dir, exist_ok=True)
print("Extracting RecognitionResources...")
with tarfile.open(RECOG_TAR, "r:gz") as tar:
    tar.extractall(path=os.path.join(OUT_DIR, "tmp_recog"))

src_recog = os.path.join(OUT_DIR, "tmp_recog", "System", "Library", "PrivateFrameworks", "VoiceServices.framework", "RecognitionResources")
dest_recog = os.path.join(vs_dir, "RecognitionResources")
if os.path.exists(dest_recog):
    shutil.rmtree(dest_recog)
shutil.move(src_recog, dest_recog)
shutil.rmtree(os.path.join(OUT_DIR, "tmp_recog"))

# 7b. SiriBootstrap
msd = os.path.join(OUT_DIR, 'Library', 'MobileSubstrate', 'DynamicLibraries')
os.makedirs(msd, exist_ok=True)
shutil.copy2(os.path.join(ROOT_DIR, 'SiriBootstrap.dylib'), msd)
shutil.copy2(os.path.join(ROOT_DIR, 'SiriBootstrap.plist'), msd)
shutil.rmtree(os.path.join(dest_sys_lib,'PrivateFrameworks','AssistantUI.framework','AssistantUI'), ignore_errors=True)
f_aui = os.path.join(dest_sys_lib,'PrivateFrameworks','AssistantUI.framework','AssistantUI')
if os.path.isfile(f_aui): os.remove(f_aui)

# 8. Place K94AP_siri.plist
sb_dir = os.path.join(dest_sys_lib, "CoreServices", "SpringBoard.app")
os.makedirs(sb_dir, exist_ok=True)
shutil.copy2(K94_PATCHED, os.path.join(sb_dir, "K94AP_siri.plist"))

print("Payload directory prepared at deb_stage!")

# Archive deb_stage into deb_stage.tar.gz
print("Packing deb_stage into deb_stage.tar.gz...")
tar_gz_path = os.path.join(ROOT_DIR, "deb_stage.tar.gz")
if os.path.exists(tar_gz_path):
    os.remove(tar_gz_path)

with tarfile.open(tar_gz_path, "w:gz") as tar:
    tar.add(OUT_DIR, arcname="deb_stage")

print(f"Packed {tar_gz_path} successfully!")
