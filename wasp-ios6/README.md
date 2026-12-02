# Wasp for iOS 6

A standalone **MusicBee Remote** client for **jailbroken iOS 6.x** devices (armv7, e.g. iPhone 4S, iPhone 5, iPad 2, iPad mini), with a secondary build for **64-bit devices on iOS 14–17** (iPhone X and newer: rootless jailbreaks and TrollStore) preserving the authentic skeuomorphic iOS 6 aesthetic.

Control your PC's [MusicBee](https://getmusicbee.com/) music player straight from your vintage iOS device. See high-resolution album artwork, browse your active queue and playlists, read synchronized lyrics, adjust volume with a tactile metallic knob, and rate tracks with skeuomorphic golden stars.

Wasp connects directly to your desktop running the [MusicBee Remote Plugin](https://github.com/musicbeeremote/mbrc-plugin) across your local Wi-Fi network. Because communication happens over plaintext TCP sockets and standard JSON on your LAN, no third-party cloud servers or external relays are involved.

---

## Features

- **Zero-Config Bonjour & UDP Auto-Discovery**:
  - Automatically searches your local Wi-Fi for running MusicBee instances using native mDNS (`_mbrc._tcp.`) and UDP broadcast fallback.
  - One-tap connection from the discovered servers list.
  - Manual IP and port configuration with persistent memory for custom home network setups.
- **Pure Skeuomorphic iOS 6 Design**:
  - Classic brushed titanium navigation bars with subtle amber underline accent.
  - Large album cover with engraved border, specular gloss, and floor reflection.
  - Heavy tactile playback buttons with metallic bezel and drop shadow.
  - Real-time metallic volume slider with knurled aluminum thumb and amber track fill.
  - Interactive 5-star rating control.
  - Dark carbon/linen textured backgrounds.
- **Rich Track Metadata & Artwork**:
  - Live song title, artist, album name, and release year.
  - Full-resolution album artwork transmitted directly from MusicBee over the socket.
  - Scrubber slider with real-time elapsed and remaining time tracking.
- **Synchronized & Plain Lyrics Reader**:
  - Automatically parses LRC timestamp tags (`[mm:ss.xx]`) to highlight and scroll to the currently active lyric line.
  - Fallback scrollable display for unsynced plain text lyrics.
  - Flip transition from the album cover or tap the top bar button.
- **Now Playing Queue Management**:
  - Live view of current playing queue.
  - Jump to any song in the queue with a single tap.
  - Swipe-to-delete items from the queue.
  - Pull-to-refresh queue synchronization.
- **Playlist Navigation**:
  - Browse all playlists saved in MusicBee.
  - Tap any playlist to start instant playback.
- **Haptic & Visual Feedback**:
  - Optional vibration feedback on song changes.
  - Optional "Keep Screen Awake" mode for desktop dock display.
- **URL Scheme Integration**:
  - Control playback remotely or via Activator actions using `wasp://play`, `wasp://pause`, `wasp://next`, `wasp://prev`, or `musicbee://`.
- **Bilingual Localization**: Full native English (`en`) and Czech (`cs`) translations.

---

## Download

Supported package formats (automatic CI builds are disabled in this public source snapshot):

| Target Platform | Architecture | Package Format |
| --- | --- | --- |
| **iOS 6.x (Classic)** | 32-bit `armv7` | `Wasp-<version>.ipa` or `com.ios6.wasp_<version>_iphoneos-arm.deb` |
| **iOS 14–17 (Rootless Jailbreak)** | 64-bit `arm64` | `com.ios6.wasp_<version>_iphoneos-arm64.deb` |
| **iOS 14–17 (TrollStore)** | 64-bit `arm64` | `Wasp-<version>-arm64.ipa` |

---

## Installation

### 1. Requirements on PC
Install the official [MusicBee Remote Plugin](https://github.com/musicbeeremote/mbrc-plugin) in MusicBee on your Windows computer:
1. Download `mbrc-plugin` and extract to `MusicBee\Plugins`.
2. In MusicBee, open **Preferences → Plugins** and verify **MusicBee Remote Plugin** is enabled.
3. Allow port 3000 through Windows Firewall if prompted.

### 2. iOS 6.x (32-bit Jailbreak)

2. Search for **Wasp** and install.
3. *Alternative manual install*:
   - Ensure **AppSync Unified** and **IPA Installer Console** are installed.
   - Transfer `Wasp.ipa` via SCP or iFunBox and run:
     ```sh
     ipainstaller -f Wasp.ipa
     ```
   - Or install the Debian package via terminal:
     ```sh
     dpkg -i com.ios6.wasp_1.0.0_iphoneos-arm.deb && uicache
     ```

### 3. iOS 14–17 (64-bit Rootless or TrollStore)
- **TrollStore**: Download `Wasp-arm64.ipa` in Safari, open with TrollStore, and tap **Install**.
- **Rootless Jailbreak (Dopamine / palera1n)**: Install `com.ios6.wasp_1.0.0_iphoneos-arm64.deb` via Sileo / Zebra or `dpkg -i`.

---

## Building

The project is compiled using Theos and GitHub Actions (`.github/workflows/build.yml`):
- `armv7` target: iOS 9.3 SDK, minimum deployment target 6.0.
- `arm64` target: iOS 16.5 SDK, minimum deployment target 14.0.

### Automated GitHub CI Workflow
Push changes or trigger builds remotely using the provided PowerShell scripts:
```powershell
.\tools\gh-push.ps1 -Message "Implement new feature"
.\tools\gh-build.ps1 -Download -Install
```

---

## Project Structure

```
wasp-ios6/
├── control                      # Theos package metadata (com.ios6.wasp)
├── Makefile                     # Dual armv7/arm64 build rules
├── entitlements.xml             # iOS 6 fake-signing entitlements
├── entitlements-arm64.xml       # Modern iOS entitlements
├── Resources/
│   ├── Info.plist               # Bundle definitions & URL schemes
│   ├── en.lproj/                # English localizations
│   └── cs.lproj/                # Czech localizations
├── tools/
│   ├── icon.svg                 # Vector master icon in skeuomorphic iOS 6 style
│   ├── gen_assets.py            # Generates all icon resolutions and launch images
│   ├── modern_bundle.py         # Transforms bundle for iOS 14–17 TrollStore
│   ├── gh-push.ps1              # Remote GitHub push tool
│   └── gh-build.ps1             # Remote CI build & download trigger
└── src/
    ├── main.m
    ├── WPAppDelegate.h / .m     # Lifecycle and URL scheme routing
    ├── WPCommon.h / .m          # Constants, macros, and notifications
    ├── Theme/
    │   └── WPTheme.h / .m       # Procedural CoreGraphics skeuomorphism
    ├── Model/
    │   ├── WPTrack.h / .m       # Track metadata & artwork
    │   ├── WPPlayerStatus.h / .m# Playback state, volume, shuffle, repeat
    │   ├── WPQueueItem.h / .m   # Queue track item
    │   ├── WPPlaylist.h / .m    # Playlist item
    │   ├── WPLyrics.h / .m      # Synced LRC / plain lyrics parser
    │   └── WPServerInfo.h / .m  # Server host & port information
    ├── Net/
    │   ├── WPBsdSocket.h / .m   # Line-buffered asynchronous TCP stream
    │   ├── WPClient.h / .m      # Protocol V4 controller & state machine
    │   └── WPDiscovery.h / .m   # Bonjour (mDNS) & UDP broadcast discovery
    └── UI/
        ├── WPNowPlayingViewController.h / .m  # Main skeuomorphic player deck
        ├── WPQueueViewController.h / .m       # Live queue table view
        ├── WPPlaylistsViewController.h / .m   # Playlists browser
        ├── WPLyricsViewController.h / .m      # Synced lyrics viewer
        ├── WPSettingsViewController.h / .m    # Connection & server management
        ├── WPRootTabBarController.h / .m      # Tab bar container
        ├── WPVolumeSlider.h / .m              # Custom metallic volume slider
        └── WPRatingView.h / .m                # 5-star interactive rating control
```

---

## Public source snapshot

Current sanitized local source snapshot, without private Git history, device configuration, credentials or compiled packages. Original local files are unchanged.

### Local builds (Linux / WSL)

Install Theos and a compatible iOS cross-toolchain. Supply SDK 6.1 for the classic build or SDK 16.5 for rootless from a source you are entitled to use. SDKs are not bundled. Deployment targets are defined in the Makefile.

```sh
export THEOS=/path/to/theos
make clean package FINALPACKAGE=1
```

Packages are written to `packages/`. Set your own `THEOS_DEVICE_IP` explicitly for installation.
