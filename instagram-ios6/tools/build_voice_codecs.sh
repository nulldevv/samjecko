#!/usr/bin/env bash
set -euo pipefail
# Portable C decoders, statically linked; no extra iOS installation or network helper.
scheme=${1:-legacy}
if [ "$scheme" = rootless ]; then arch=arm64; sdk=16.5; minimum=14.0; host=aarch64-apple-darwin; else arch=armv7; sdk=9.3; minimum=5.0; host=arm-apple-darwin; fi
root=$(pwd)
prefix="$root/vendor/voice-codecs/$arch"
mkdir -p "$prefix" "$root/.voice-codec-build/$arch"
cd "$root/.voice-codec-build/$arch"
fetch() {
 local name=$1 url=$2 sha=$3
 curl -fsSL --retry 3 "$url" -o "$name.archive"
 echo "$sha  $name.archive" | sha256sum -c -
 mkdir -p "$name"
 tar -xf "$name.archive" -C "$name" --strip-components=1
}
fetch ogg https://downloads.xiph.org/releases/ogg/libogg-1.3.6.tar.xz 5c8253428e181840cd20d41f3ca16557a9cc04bad4a3d04cce84808677fa1061
fetch opus https://downloads.xiph.org/releases/opus/opus-1.6.1.tar.gz 6ffcb593207be92584df15b32466ed64bbec99109f007c82205f0194572411a1
fetch opusfile https://downloads.xiph.org/releases/opus/opusfile-0.12.tar.gz 118d8601c12dd6a44f52423e68ca9083cc9f2bfe72da7a8c1acb22a80ae3550b
tool="$THEOS/toolchain/linux/iphone/bin"
export CC="$tool/clang -target $arch-apple-ios$minimum -isysroot $THEOS/sdks/iPhoneOS$sdk.sdk"
pick_tool() {
 for candidate in "$tool/$1" "$tool/$2" "$(command -v "$1" || true)"; do
  if [ -x "$candidate" ]; then printf '%s' "$candidate"; return; fi
 done
 echo "Missing archive tool $1" >&2; exit 1
}
export AR=$(pick_tool llvm-ar ar) RANLIB=$(pick_tool llvm-ranlib ranlib) STRIP=true
export CFLAGS="-Os -fPIC -fvisibility=hidden -fno-stack-protector"
export CPPFLAGS="-I$prefix/include -I$prefix/include/opus" LDFLAGS="-L$prefix/lib"
export PKG_CONFIG_LIBDIR="$prefix/lib/pkgconfig"
common=(--host="$host" --build=x86_64-pc-linux-gnu --prefix="$prefix" --disable-shared --enable-static)
(cd ogg && ./configure "${common[@]}" --disable-docs && make -j2 && make install)
(cd opus && ./configure "${common[@]}" --disable-doc --disable-extra-programs --disable-asm --disable-intrinsics --disable-rtcd --disable-deep-plc --disable-dred --disable-osce --disable-qext --disable-stack-protector && make -j2 && make install)
(cd opusfile && DEPS_CFLAGS="$CPPFLAGS" DEPS_LIBS="$LDFLAGS -logg -lopus" \
 ./configure "${common[@]}" --disable-http --disable-examples --disable-doc && make -j2 && make install)
mkdir -p "$root/Resources/licenses"
cp ogg/COPYING "$root/Resources/licenses/libogg-COPYING.txt"
cp opus/COPYING "$root/Resources/licenses/libopus-COPYING.txt"
cp opusfile/COPYING "$root/Resources/licenses/opusfile-COPYING.txt"
