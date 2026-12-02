# Local source builds (Linux / WSL)

This snapshot contains the launcher, iOS runtime port and build scripts. It does
not contain Minecraft, OptiFine, downloaded Java runtimes, SDKs, device settings,
build archives or screenshots. Historical performance claims in README.md were
not re-tested during this migration.

Install Theos, its Linux iOS cross-toolchain, an appropriately obtained iOS 9.3
SDK, a host JDK 8, Python 3 with Pillow, rsvg-convert, and the compiler/build
dependencies listed in `.github/workflows/jre.yml` and `lwjgl.yml`. Forgejo Actions
is disabled; the old workflows are reference material, not active build services.

Set `THEOS` and `HOST_JAVA_HOME` for your machine. From the repository root:

```sh
bash jvm/build.sh all
bash lwjgl/build.sh all
mkdir -p Resources/jre Resources/lwjgl vendor/fetched/jni
cp -a jvm/out/jre/. Resources/jre/
cp -a lwjgl/out/lwjgl/. Resources/lwjgl/
cp lwjgl/out/gen/jni/jni.h lwjgl/out/gen/jni/jni_md.h vendor/fetched/jni/
python3 tools/gen_assets.py Resources
mkdir -p build-local/helpers build-local/test Resources/java Resources/test
"$HOST_JAVA_HOME/bin/javac" -source 1.8 -target 1.8 -d build-local/helpers src/Java/helpers/*.java
"$HOST_JAVA_HOME/bin/jar" cf Resources/java/kostka-helpers.jar -C build-local/helpers .
"$HOST_JAVA_HOME/bin/javac" -source 1.8 -target 1.8 -d build-local/test jvm/test/*.java
"$HOST_JAVA_HOME/bin/jar" cf Resources/test/hello.jar -C build-local/test .
make clean package FINALPACKAGE=1
```

Keep the dependency license files produced by the runtime builds alongside their
binaries. The existing rootless target builds an arm64 launcher, but this tree's
runtime ports are armv7: an arm64 launcher alone cannot run Minecraft.

The source migration did not build or device-test this sequence. Scripts fetch
upstream dependencies at their configured versions and require network access.
Do not commit generated runtime folders, jars, game downloads or account data.

## License scope

The root MIT license covers original launcher/tooling code. The HotSpot port
under `jvm/hotspot` retains GPL-2.0-only headers; a Classpath exception must not
be assumed for those files. `jvm/jdk` files explicitly designate the Classpath
exception. See their headers and the complete OpenJDK license and assembly
exception under `LICENSES/`. LWJGL adaptations retain BSD-3-Clause, including
the backend and AWT support. These licenses are not replaced by the root MIT.
