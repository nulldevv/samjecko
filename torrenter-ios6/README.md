# Torrenter for iOS 6

Universal (iPhone + iPad) native **BitTorrent client** for **jailbroken iOS 5.0–10.3** devices (`armv7`, e.g. iPhone 4S, iPhone 5, iPad 2, iPad mini), with a secondary build for **64-bit devices on iOS 14–17** (`arm64`: rootless jailbreaks and TrollStore) preserving the authentic skeuomorphic iOS 6 aesthetic.

Inspired by **LibreTorrent** on Android: standalone, privacy-respecting, feature-packed torrent management directly on vintage hardware with zero cloud dependencies or external relay servers.

---

## Why it is special

1. **Standalone Native Protocol Engine**:
   Torrenter implements pure C & Objective-C BitTorrent protocol decoding (Bencode BEP 3, piece hashing, UDP tracker BEP 15, HTTP/HTTPS tracker BEP 3, pipelined 16KB sub-piece requests, rarest-first and sequential piece picker). All torrent transfers happen directly between your iOS device and the peer swarm.

2. **Standalone Modern TLS 1.2+ Stack**:
   Modern BitTorrent trackers (e.g. OpenTrackr, Ubuntu, Linux tracker swarms) enforce modern TLS 1.2/1.3 ciphers that the vintage iOS 6 `SecureTransport` cannot negotiate. Torrenter embeds **Mbed TLS 3.6.7** and Mozilla's root CA bundle so HTTPS trackers announce directly with zero SSL handshaking errors.

3. **Background Execution & Audio Keepalive Daemon**:
   iOS aggressively suspends network sockets when the screen is locked or another app is opened. Torrenter incorporates both `UIBackgroundTaskIdentifier` management and an optional background silent audio keepalive stream. Torrents continue downloading at full speed overnight or while using other apps.

4. **Sequential Download Mode (Stream Ready)**:
   Toggle sequential piece downloading on any media torrent. Torrenter downloads pieces in chronological order from first to last, allowing you to preview and play videos in the built-in media player (`MPMoviePlayerViewController`) before the entire file finishes downloading.

5. **Iconic iOS 6 Brat Aesthetic**:
   Vibrant Charli XCX "Brat" acid lime green accents, glossy striped skeuomorphic progress bars, glass shine navigation bars, and visual piece allocation matrix.

---

## Features

- **Torrent & Swarm Management**:
  - Add torrents via Magnet link (`magnet:?xt=urn:btih:...`) with automatic BTIH hex and Base32 parsing.
  - Open `.torrent` files directly from Safari, Mail, iFile, or the in-app Downloads folder.
  - Add via direct URL (`http://` or `https://`).
  - Real-time torrent list with authentic iOS 6 glossy status badges (Blue "Downloading", Green "Seeding", Orange "Checking...", Grey "Paused", Red "Error").
  - Animated glossy striped progress bar reflecting true verification state.
  - Segmented list filter: `All` | `Active` | `Downloading` | `Completed` | `Paused`.
  - Search bar for quick filtering across large libraries.
- **Detailed Torrent Inspector**:
  - **Overview / Info**: SHA-1 info hash, piece count, piece length, save directory, dates, and live transfer statistics.
  - **Files**: Complete file tree with size, per-file completion percentage, priority toggle (Skip, Low, Normal, High), and file selection.
  - **Trackers**: Multi-tier tracker list, HTTP/HTTPS and UDP announce status, seeders/leechers counts, and manual "Announce Now" trigger.
  - **Peers**: Connected peer list, client software detection (`LibreTorrent`, `qBittorrent`, `uTorrent`, `Torrenter`, `Deluge`, `Vuze`), IP:port, transfer rates, and BEP 3 flags.
  - **Pieces Visualizer**: High-density interactive piece map showing completed pieces in vivid emerald green and pending pieces in dark slate.
- **Downloads Browser & Media Player**:
  - Built-in file manager for completed downloads in `~/Documents/Downloads`.
  - Native playback of MP4, M4V, MOV, and MP3 files.
  - "Open In..." support via `UIDocumentInteractionController` to send files to VLC, iFile, or other apps.
- **Battery & Network Controls**:
  - "Wi-Fi Only" toggle to prevent cellular data consumption.
  - "Audio Keepalive" toggle for screen-off downloads.
  - "Completion Notifications" via `UILocalNotification`.
  - Seed ratio limits (e.g. 1.0) and "Stop when seeded" option.
- **Authentic iOS 6 Skeuomorphic Design**:
  - Textured brushed metal navigation bars, embossed fonts, metallic segmented controls, and leather/linen textures.
  - Classic light mode and dark mode toggle.
  - Full English (`en`) and Czech (`cs`) localization.

---

## Build and source

Theos and GitHub Actions build both architectures:
- `armv7` targeting jailbroken iOS 5.0–10.3 (iOS 9.3 SDK)
- `arm64` targeting iOS 14–17 (iOS 16.5 SDK, rootless .deb and TrollStore .ipa)

```bash
# Build armv7 package (iOS 5-10)
make package FINALPACKAGE=1

# Build arm64 rootless package (iOS 14-17)
make package THEOS_PACKAGE_SCHEME=rootless FINALPACKAGE=1
```

Self-tests can be run directly on device or in an SSH terminal:
```bash
/Applications/Torrenter.app/Torrenter --test
```

## Public source snapshot

Current sanitized local source snapshot, without private Git history, device configuration, credentials or compiled packages. Original local files are unchanged.

### Local builds (Linux / WSL)

Install Theos and a compatible iOS cross-toolchain. Supply SDK 9.3 for the classic build or SDK 16.5 for rootless from a source you are entitled to use. SDKs are not bundled. Deployment targets are defined in the Makefile.

```sh
export THEOS=/path/to/theos
make clean package FINALPACKAGE=1
```

Packages are written to `packages/`. Set your own `THEOS_DEVICE_IP` explicitly for installation.

See [BUILD-LOCAL.md](BUILD-LOCAL.md) for required dependency preparation before running make.
