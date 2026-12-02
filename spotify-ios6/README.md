# Sixify - Spotify on iOS 5–10

An unofficial Spotify client for jailbroken iOS 5–10 (iPad 2 / iPhone 4S era) and, as a second build of the same
sources, for 64-bit devices with iOS 14–17 (iPhone X and newer: rootless jailbreaks and TrollStore), in English and
Czech, in the look of Spotify's own iPad app of 2012: charcoal panels, glossy black bars, the green of the time. It
plays music by itself on the device - no phone needed once you are logged in.

- **Home**: a greeting, recently played, your top artists and songs, your playlists, new releases, featured playlists
- **Search** as you type: songs, artists, albums, playlists, podcasts; recent searches; browse categories
- **Your library**: Liked Songs, playlists (create one, add and remove songs), saved albums, followed artists, podcasts
- **Album, playlist, artist and podcast pages**: play, shuffle, save / follow; an artist's popular songs, albums,
  singles, appearances, related artists and biography
- **Playback**: queue ("play next", "add to queue"), shuffle, repeat (all / one), song radio, autoplay of similar
  songs when the music runs out, gapless, normalized volume, quality up to 320 kbit/s (Ogg Vorbis)
- **Now playing** full screen with big artwork, **synced lyrics**, the queue; the lock screen and the headphone
  remote work, music goes on in the background
- **Spotify Connect**: Sixify is in the device list of your Spotify apps (phone, computer) - hand the music over to
  the iPad from the phone and control it from there (play, pause, skip, seek, shuffle, repeat, queue, volume); music
  started on the iPad shows on the phone too
- **Offline music**: download songs, albums and playlists; an account-scoped persistent queue, pause/resume,
  progress, bounded network retries, separate download quality, refresh a downloaded playlist, remove downloads.
  Downloaded songs, albums, artists and playlists are searchable without a connection. Saved catalog pages,
  lyrics and pinned covers remain available after relaunch. Use Library → Downloads → Manage for offline mode.
- **Storage and diagnostics**: separate audio, saved pages, covers and library sizes; retain or remove local data
  at logout; review, edit, copy or email a report containing allowlisted device/playback fields, without credentials.
- iPad: a sidebar with your playlists and a player bar along the bottom; iPhone: tabs and a compact player bar

Sixify is not affiliated with, endorsed by or associated with Spotify. It needs **Spotify Premium**.

## Logging in with a code

Choose **Log in with a code**, open https://spotify.com/pair on a current browser, enter the code and approve access.
The browser handles the Spotify login; Sixify never asks for your Spotify password. The same option is in Account
settings. Spotify may label the authorization as Spotify for Desktop. No private helper server is required.

## Logging in from Spotify Connect

1. Put the iPad and your phone on the same Wi-Fi and open Sixify.
2. Open Spotify on the phone, start playing anything, tap the devices button and pick **Sixify (iPad)**.
3. Sixify logs in by itself and keeps the login; from then on everything is controlled in Sixify.

This is Spotify Connect's zeroconf login: the phone's Spotify app sends a login meant for this device, encrypted
for it. Sixify never sees or stores the password; it keeps only the reusable credentials Spotify hands out (in the
keychain). Settings - Log out forgets them.

Once logged in, "Sixify (iPad)" stays in the device list of all your Spotify apps while Sixify is open (or playing in
the background): pick it to move the music to the iPad, then use the phone as a remote.

## How it works

Sixify talks to Spotify the way librespot does, all on the device:

- the **access point** connection (Diffie-Hellman, the server's RSA signature, the Shannon stream cipher) for the
  login, the account's country and product, the audio file keys and Mercury requests
- **login5** and the **client token** (with Spotify's hash-cash puzzles) for the access token
- Spotify's own **GraphQL API** (api-partner.spotify.com/pathfinder, the one the desktop and web clients use) for
  Home, search, browsing, album / artist / playlist / podcast pages, the library, saving and playlist edits; the
  **spclient** for track metadata, the audio file locations, lyrics, radio and creating playlists. (The public Web API
  is not used: it answers librespot's client id with "API rate limit exceeded", as every librespot-based app shares
  its quota.)
- the audio file from Spotify's CDN, decrypted with AES-128-CTR, decoded by stb_vorbis and played through an
  AudioQueue; the next song is prepared while the current one plays
- **Spotify Connect** as librespot does it: the "dealer" websocket brings the cluster updates and the commands (gzip
  JSON), the device and its player state go to the connect-state service (as JSON), a transfer's state is read from
  its protobuf, contexts are resolved through the spclient

Every HTTPS connection goes through Sixify's own TLS layer (Mbed TLS), since iOS 6 cannot talk to modern servers.

## Installing on the device

By hand: the IPA installs with `ipainstaller -f Sixify-<version>.ipa` (AppSync Unified), or the DEB with `dpkg -i` then
`su mobile -c uicache`.

On iOS 14–17 (64-bit): with a rootless jailbreak add the same repository in Sileo or Zebra, or install the
`iphoneos-arm64` `.deb` with `dpkg -i` (it goes into `/var/jb/Applications`); without a jailbreak open
`Sixify-<version>-arm64.ipa` in [TrollStore](https://github.com/opa334/TrollStore). The arm64 build is also tested on a rootless iPhone.

## Building

GitHub Actions builds the packages twice from one source tree (see `.github/workflows/build.yml`): armv7 for iOS 5–10
(Theos, the iOS 9.3 SDK, deployment target 5.0) and, with `make package THEOS_PACKAGE_SCHEME=rootless`, arm64 for
iOS 14–17 (the iOS 16.5 SDK, deployment target 14.0; the `.deb` for rootless jailbreaks, the `-arm64.ipa` for
TrollStore). The differences live in `src/Util/S6Modern.m` and `tools/modern_bundle.py`. Mbed TLS and the CA bundle
are fetched during the build; the icon and launch images are generated from `tools/icon.svg`.
`tools/gh-build.ps1 -Download -Install` fetches both builds and installs on the iPad, `-InstallIPhone` the arm64
`.deb` on the iPhone (`tools/iphone.ps1`).

## Project layout

```
src/Spotify/  the protocol: access point, session, tokens, Web API, spclient, zeroconf login, models
src/Audio/    downloading and decrypting audio files, the Vorbis decoder, the audio output, the engine, the player
src/UI/       the screens and the theme (all artwork is drawn in code)
src/Net/      the TLS socket, HTTP, images
src/Util/     settings, keychain, helpers
vendor/       stb_vorbis, the Mbed TLS configuration
tools/        build, push and iPad helper scripts, the icon
Resources/    Info.plist, the English and Czech texts
```

## Offline storage and implementation notes

Offline functionality is independently written Objective-C in the existing Sixify architecture.
No Xpotify binary, source, artwork or UI resources are incorporated. Public protocol schemas and observed Spotify
responses inform the wire format.

Audio is authenticated and encrypted locally with a per-account random key, using Sixify's existing crypto and
keychain layer. Atomic audio writes precede committing the download index. No signed CDN URL or access token is
needed for playback of an already saved file. Local data is excluded from system backup. Browse cache is bounded;
lyrics and cover copies belonging to downloads are retained until removal of local data. Interrupted transfers
restart when the persistent queue resumes; partially downloaded audio is not committed as playable music.

Debug-only `sixify:offlinetest` exercises audio roundtrip, tamper rejection, account isolation, stable browsing keys,
search, collection persistence and removal in disposable storage. Debug commands require Documents/debug.

## iOS 5–10 compatibility

The legacy armv7 package targets iOS 5.0 and allows installation through iOS 10.x. The separate modern arm64
package retains its iOS 14+ IPA / iOS 15+ rootless DEB requirements. Missing Foundation subscript and firstObject
selectors are installed only when absent; platform implementations are never replaced. Availability checking
for the iOS 5 SDK target is mandatory in CI. Runtime checks still gate modern-only UI APIs.

Physical iOS 5 and iOS 7–10 device testing is separate from compilation and Mach-O inspection; a successful build
alone is not evidence of streaming or hardware decoding on every device.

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
