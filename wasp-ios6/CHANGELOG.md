# Changelog

All notable changes to **Wasp** will be documented in this file.

## [1.0.1] - 2026-11-07

- Added a Now Playing preference that places the cover on the left and track details on the right.

## [1.0.0] - 2026-10-19

### Added
- Initial release of Wasp, an authentic MusicBee Remote client for iOS 6.
- Full support for 32-bit legacy devices on iOS 6.x (`armv7`) and 64-bit devices on iOS 14–17 (`arm64`, TrollStore / rootless jailbreak).
- **Core Networking**:
  - Direct local LAN TCP socket connection with newline-delimited JSON wire framing.
  - Native Bonjour / mDNS service discovery for `_mbrc._tcp.` via `NSNetServiceBrowser`.
  - Fallback UDP broadcast discovery on port 3000.
  - Auto-reconnect to last active server.
- **Player Deck (Now Playing)**:
  - Procedural skeuomorphic iOS 6 design: linen textures, brushed metal buttons, and amber highlights.
  - Real-time track scrubber with live elapsed and remaining time labels.
  - Custom knurled aluminum volume slider with glowing amber track.
  - Interactive 5-star rating widget with tap and drag gestures.
  - Large album cover with engraved silver bezel and glossy floor reflection.
  - Shuffle (Off, Shuffle, Auto-DJ) and Repeat (None, All, One) toggles.
- **Queue & Playlists**:
  - Live Now Playing queue view with active song indicator.
  - Tap-to-play and swipe-to-delete queue items.
  - MusicBee playlist browser with instant playback trigger.
- **Lyrics**:
  - Synchronized LRC lyrics reader with real-time active line highlighting and auto-scrolling.
  - Plain text lyrics fallback.
- **Customization & System**:
  - Bilingual localization: English (`en`) and Czech (`cs`).
  - Optional vibration feedback on song changes.
  - Optional "Keep Screen Awake" setting for desktop docks.
  - URL Scheme support for external automation (`wasp://play`, `wasp://pause`, `wasp://next`, `wasp://prev`, `musicbee://`).
