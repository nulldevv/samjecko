#!/usr/bin/env python3
"""Package a staged legacy PCAPiOS app for AppSync."""

import plistlib
import shutil
import subprocess
import sys
import tempfile
import zipfile
from pathlib import Path


app = Path(sys.argv[1]).resolve()
output = Path(sys.argv[2]).resolve()
with tempfile.TemporaryDirectory() as directory:
    root = Path(directory)
    bundle = root / "Payload" / app.name
    shutil.copytree(app, bundle)
    info_path = bundle / "Info.plist"
    with info_path.open("rb") as file:
        info = plistlib.load(file)
    if info["CFBundleIdentifier"] != "com.ios6.pcapios":
        raise ValueError("Expected the staged PCAPiOS application")
    info["CFBundleIdentifier"] = "com.ios6.pcapios.ipa"
    info["CFBundleDisplayName"] = "PCAPiOS IPA"
    for url_type in info["CFBundleURLTypes"]:
        url_type["CFBundleURLName"] = info["CFBundleIdentifier"]
        url_type["CFBundleURLSchemes"] = ["pcapios-ipa"]
    with info_path.open("wb") as file:
        plistlib.dump(info, file, sort_keys=False)
    subprocess.run(["ldid", "-S", bundle / info["CFBundleExecutable"]], check=True)
    with zipfile.ZipFile(output, "w", zipfile.ZIP_DEFLATED) as archive:
        for path in sorted(bundle.rglob("*")):
            archive.write(path, path.relative_to(root))
