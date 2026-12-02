#!/usr/bin/env bash
set -euo pipefail

out=$(realpath "$1")
mkdir -p "$out"
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT

source_name=cpython-ios6-196e897.tar.gz
wheel=pip-25.3-py3-none-any.whl
upstream=fsrg-python3-upstream.deb
download() {
    local file="$out/$1" url=$2 hash=$3
    if [[ ! -e $file ]]; then
        curl -fsSL --retry 2 "$url" -o "$stage/$1"
        mv "$stage/$1" "$file"
    fi
    printf '%s  %s\n' "$hash" "$file" | sha256sum --check --status
}

download "$upstream" https://alex-fsrg.github.io/repo/debs/python3.deb \
    764583944f40e70d00f54ad6e739e0223de2a5d8f499dc1b7c734499ee4ef332
download "$source_name" https://codeload.github.com/Alex-FSRG/cpython-ios6-armv7/tar.gz/196e897b0da4161ed5ca09de730fd87e72098777 \
    a7ef6a86000f66ba5c6167a72764292b024cde05143e27bcf583d21040d3380a
download "$wheel" https://files.pythonhosted.org/packages/44/3c/d717024885424591d5376220b5e836c2d5293ce2011523c9de23ff7bf068/pip-25.3-py3-none-any.whl \
    9655943313a94722b7774661c21049070f6bbb0a1516bf02f7c8d5d9201514cd

package="$stage/package"
dpkg-deb --extract "$out/$upstream" "$package"
python_dir="$package/usr/local/lib/python3.10"
doc="$package/usr/share/doc/com.ios6.kodium-python"
mkdir -p "$python_dir/lib-dynload" "$python_dir/site-packages" "$doc" \
    "$package/usr/local/bin" "$package/DEBIAN"
python3 - "$out/$wheel" "$python_dir/site-packages" "$out/$source_name" "$doc" <<'PY'
import sys
import tarfile
import zipfile
from pathlib import Path, PurePosixPath

wheel, packages, source, docs = map(Path, sys.argv[1:])
with zipfile.ZipFile(wheel) as archive:
    archive.extractall(packages)
with tarfile.open(source) as archive:
    for member in archive:
        path = PurePosixPath(member.name)
        parts = path.parts[1:]
        if not member.isfile():
            continue
        if parts == ("LICENSE",):
            (docs / "CPython-LICENSE").write_bytes(archive.extractfile(member).read())
        elif len(parts) == 4 and parts[:2] == ("Modules", "src") and (
            parts[-1].startswith(("COPYING", "LICENSE")) or
            parts[2] == "ncurses-5.9" and parts[-1] == "README"
        ):
            (docs / (parts[2] + "-" + parts[3])).write_bytes(archive.extractfile(member).read())
PY
test -s "$doc/CPython-LICENSE"
test -s "$doc/openssl-1.1.1w-LICENSE"
test -f "$python_dir/site-packages/pip/__main__.py"

cat > "$doc/README" <<'EOF'
Kodium Python packages Alex FSRG's CPython 3.10.11 port for iOS 6 / ARMv7.
The executable and standard library are from the author's 28.09.2026 release.
This package normalizes ownership and permissions and includes pip 25.3.

Corresponding source (CPython, port patches, bundled libraries and build notes):
<source-archive-url>
https://github.com/Alex-FSRG/cpython-ios6-armv7/tree/196e897b0da4161ed5ca09de730fd87e72098777

pip source and license: https://pypi.org/project/pip/25.3/#files
Pip and its vendored licenses are installed with its .dist-info directory.
EOF
cat > "$package/usr/local/bin/pip3" <<'EOF'
#!/bin/sh
exec /usr/sbin/python3 -m pip "$@"
EOF
cat > "$package/DEBIAN/control" <<'EOF'
Package: com.ios6.kodium-python
Name: Kodium Python
Version: 3.10.11-1
Architecture: iphoneos-arm
Maintainer: Developer
Author: Alex FSRG
Section: Terminal Support
Depends: firmware (>= 6.1), firmware (<< 7.0)
Conflicts: com.fsrgteam.python3
Homepage: https://github.com/Alex-FSRG/cpython-ios6-armv7
Description: CPython 3.10 with pip for Kodium on iOS 6.1–6.1.6.
 Packaged from Alex FSRG's ARMv7 port. Supports pure Python libraries.
EOF
printf 'Installed-Size: %s\n' "$(du -sk "$package" | cut -f1)" >> "$package/DEBIAN/control"

find "$package" -type d -exec chmod 0755 {} +
find "$package" -type f -exec chmod 0644 {} +
find "$python_dir" -type f -name '*.so' -exec chmod 0755 {} +
chmod 0755 "$package/usr/sbin/python3" "$package/usr/local/bin/pip3"
dpkg-deb -Zgzip -z9 --root-owner-group --build "$package" \
    "$out/com.ios6.kodium-python_3.10.11-1_iphoneos-arm.deb"
