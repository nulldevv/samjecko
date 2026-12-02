# iOS 6 & Legacy iOS App Collection

Publicly publishable source code collection covering **45 iOS projects** (applications, tweaks, compatibility ports, and shared TLS/UI networking tooling) targeting iOS 5 / iOS 6 (32-bit `armv7`) and rootless iOS 14–17 (`arm64`).

## Build Notes

- Private configuration files, signing keys, compiled binaries/packages, and local environment paths are excluded.
- Third-party dependencies (such as Mbed TLS, Mozilla CA roots, opus, libwebp, etc.) are not bundled; refer to each project's `BUILD-LOCAL.md` or `Makefile` for local dependency preparation before building with Theos.
- Projects requiring external API keys or OAuth client IDs (such as `youtube-ios6` and `twitch-ios6`) expect those values to be supplied locally via build flags or `Config/` headers.

## Projects (45)

| Folder | Description |
|---|---|
| `aichat-ios6` | AI Chat — multi-provider LLM chat client for legacy iOS |
| `artlight-ios6` | Artlight — GameStream client for Sunshine and Apollo |
| `atvremote-ios6` | ATVRemote — remote control for Android/Google TV |
| `authenticator-ios6` | Authenticator — offline TOTP/HOTP 2FA code generator |
| `backcap-ios6` | Backcap — background app limiter tweak and preferences UI |
| `browser-ios6` | Surfari — native web browser with modern TLS and JS/CSS compatibility |
| `cloudwave-ios6` | CloudWave — SoundCloud audio player |
| `craftguide-ios6` | CraftGuide / BlockGuide — offline crafting and survival guide |
| `duolearn-ios6` | DuoLearn — language-learning client |
| `gfn-ios6` | GFN6 — GeForce NOW streaming client |
| `imic-ios6` | iMic — wireless microphone streaming app with Python PC receiver |
| `instagram-ios6` | Gramify — native Instagram client |
| `kick-ios6` | Kicker — native Kick streaming and chat client |
| `kiwix-ios6` | Wikie — offline Wikipedia and OpenZIM reader |
| `kodium-ios6` | Kodium — code editor with terminal shell package |
| `kostka-ios6` | MC6 / Kostka — Java runtime port and Minecraft launcher |
| `lynxie-ios6` | Lynxie — text-first web browser |
| `mangabox-ios6` | MangaBox — manga and webtoon reader |
| `nasa-ios6` | NASA proxy & binary patching tooling for the legacy NASA iOS app |
| `newfeatures-ios6` | iOS 6 Modern Features — modular jailbreak tweak |
| `opengrind-ios6` | OGrind — independent legacy iOS client |
| `PCAPiOS` | PCAPiOS — HTTP/TLS request inspector and packet capture tool |
| `photomath-ios6` | ShutterCalc — camera math solver |
| `realnews-ios6` | RealNews — native RSS and Atom feed reader |
| `redditor-ios6` | Redditor — native Reddit client |
| `respring-ios6` | Respring — utility app and CLI to restart SpringBoard |
| `shazamer-ios6` | Shazamer — acoustic music recognition client |
| `siri-ios6-port` | Siri/Dictation research and patching tools for iPad 2 (iOS 6) |
| `southpark-ios6` | City VOD — streaming video client |
| `spotify-ios6` | Sixify — native Spotify client |
| `steamie-ios6` | Steamie — native Steam client |
| `tailscale-ios6` | MeshNet — Tailscale and Headscale client |
| `tiktok-ios6` | TikTak — TikTok viewer with Python helper |
| `tiktok-plus-ios6` | TikTak+ — direct-device TikTok client |
| `timetable-ios6` | TimeTable — public transport departures and journey planner |
| `tlskit` | Shared HTTP/TLS networking and iOS 6 compatibility helpers |
| `torrenter-ios6` | Torrenter — native BitTorrent client |
| `twitch-ios6` | Twitcher — native Twitch client |
| `twitter-ios6` | Chirpie — X / Twitter client with Python helper |
| `vidbox-ios6` | Vidbox — streaming video client |
| `vine-ios6` | ReVine — diVine integration tweak for legacy Vine |
| `wasp-ios6` | Wasp — MusicBee Remote client |
| `whatsapp-ios6` | Wazzup — native WhatsApp client |
| `youtube-ios6` | Tubie — native YouTube client |
| `ytmusic-ios6` | Muzika — YouTube Music and Apple Music library client |
