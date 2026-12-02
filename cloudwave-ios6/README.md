# CloudWave (iOS 6)

SoundCloud streaming audio player for iOS 5.0 - 10.3 (armv7).

## Features
- **SoundCloud Player**: Stream tracks with animated waveform artwork, scrubber seek, and lock screen media info (`MPNowPlayingInfoCenter`).
- **Background Playback**: Continues playing music seamlessly when switching apps or locking the device.
- **Search & Discover**: Real-time track search across titles, artists, and remixes.
- **Curated Genres**: Electronic, Ambient / Synth, Lo-Fi Chillout, Rock, Hip-Hop.

## Building
```bash
export THEOS=~/ios6dev/theos
make package FINALPACKAGE=1
```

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
