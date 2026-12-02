# DuoLearn

Language-learning application for legacy iOS, targeting armv7 iOS 5 with an
iOS 6-style interface. Source includes course trees, lessons, flashcards,
progress tracking, settings and a Duolingo service integration.

See BUILD-LOCAL.md for dependency preparation. This is a source publication;
current upstream login, course and audio availability have not been verified
as part of the migration. The app is independent of Duolingo.

Original code is MIT. See THIRD-PARTY-NOTICES.md for dependency and content scope.

## Public source snapshot

Current sanitized local source snapshot, without private Git history, device configuration, credentials or compiled packages. Original local files are unchanged.

### Local builds (Linux / WSL)

Install Theos and a compatible iOS cross-toolchain. Supply SDK 9.3 for the classic build from a source you are entitled to use. SDKs are not bundled. Deployment targets are defined in the Makefile.

```sh
export THEOS=/path/to/theos
make clean package FINALPACKAGE=1
```

Packages are written to `packages/`. Set your own `THEOS_DEVICE_IP` explicitly for installation.

See [BUILD-LOCAL.md](BUILD-LOCAL.md) for required dependency preparation before running make.
