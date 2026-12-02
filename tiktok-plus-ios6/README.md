# TikTak+

An unofficial TikTok viewer for classic iOS, with an iOS 6 interface in Czech and English. Version 0.5.0 connects directly to TikTok and no longer needs a Raspberry Pi/helper server. It remains a work in progress; see the verified capabilities and limits below.

Public Explore, creator profiles/posts, video and photo links, comments/replies, local saved posts, topic/language preferences and an on-device recommendation model share the native player and bundled TLS stack. TikTok can restrict undocumented endpoints; restricted search/account content is reported explicitly.

The local library includes the last 200 actually watched posts and searchable saved/history lists (author, caption, hashtag or sound, ignoring case and accents). History can be disabled, cleared or edited one post at a time. Hold a video for 0.5×/1×/1.5×/2× playback when the device/media supports it. The feed picker provides direct access to Explore, For You and Following and marks the current selection; account feeds can still be refused by TikTok.

Saved posts can be organized into named collections and a Watch later queue. Favorite creators and sounds have searchable local lists; profile pages also offer a favorite button. Feed filters can hide creators, words/phrases, photo posts and videos longer than a chosen limit. These are device preferences, independent of TikTok follows/blocks. Video menus include ±10-second seeking, restart, clean view, caption copying and post details. Default playback speed and a 15/30/60/90-minute sleep timer are available; comments can be opened in full or copied. Long menus scroll and keep the classic glossy appearance.

Session import is optional. Export cookies for a signed-in tiktok.com browser session to `ttsession.json`, copy it into the app’s Documents folder using File Sharing/Filza, and import it in Settings. The account is verified directly with TikTok and stored in the device Keychain. Never send session exports to an issue tracker or chat. The app deletes the import file only after successful secure storage. Local saved posts and favorite creators are separate from TikTok likes and follows.

## What works in 0.5.0

- Direct public Explore playback, creator profiles/posts and reading comments/replies.
- Optional verified session import, stored in the device Keychain; the imported file is deleted after successful secure storage.
- Personal For You, Following and the account's liked-video grid: verified with a real account on iPhone X / iOS 16.7.16. Viewing liked videos does not mean sending a new like works.
- Searchable local saved/history lists, collections, Watch later, local favorite creators/sounds and feed filters.
- Playback speed/seek controls, sleep timer and classic Czech/English interface. Device/media capabilities can limit faster playback.
- Rounded icons; legacy armv7 iOS 6–10, separate arm64 IPA iOS 14+ and rootless package iOS 15+.

## What does not work or is not verified

- **Sending a real TikTok like is currently blocked by TikTok's device verification** (TicketGuard 1101/1104 in live tests). The app does not falsely mark the action successful.
- Follow/unfollow, comment/reply posting, comment likes and deleting own comments have request/UI implementations but **are not confirmed working**. Do not rely on them.
- Notifications, uploads and direct messages are unavailable.
- Keyword search was refused in hardware tests. A public hashtag page worked; sound pages, LIVE streams and all photo-post cases have not been fully verified. TikTok may restrict these endpoints.
- Cookie import proves the signed-in account; it does not guarantee authorization for account writes. This release does not include a new supported browser/QR login flow.

Earlier public playback, library and interface checks ran on iPad 2 / iOS 6.1.3 and iPhone X. The final build 19 runtime checks and real account action attempts ran only on iPhone at the owner's request; the final iOS 6 artifact was built and checked by CI. This release is not a claim of complete TikTok compatibility.

Česky: Aplikace se připojuje přímo k TikToku, pomocný server nepotřebuje. Má klasický vzhled iOS 6 a české i anglické texty. Přihlášení je volitelné; cookies se ověřují u TikToku a ukládají do zabezpečeného úložiště zařízení. Na iPhonu bylo ověřeno přihlášení, osobní Pro tebe, Sledované, oblíbená videa a přehrávání. Skutečné lajky TikTok blokuje při ověřování zařízení; sledování účtů, odesílání komentářů a další změny účtu nejsou potvrzené jako funkční. Oznámení, nahrávání a soukromé zprávy nejsou dostupné. Hledání a další omezené endpointy nemusí fungovat.

## Build

Theos with the iOS 9.3 SDK: `make package` builds the iOS 6–10 armv7 package. `make package THEOS_PACKAGE_SCHEME=rootless` uses the iOS 16.5 SDK for the modern arm64 build (iOS 14+ IPA, rootless iOS 15+ package). GitHub Actions fetches mbedTLS/CA certificates, generates rounded icon sizes and launch assets, checks source compatibility and builds both packages plus native parser fixture runners.

See [the direct client design and limitations](docs/direct-client.md), [native fixture tests](tests/direct_parser_tests.m), and [third-party attribution](docs/third-party.md). `docs/login-plan.md` is a historical proposal, not the current design.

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
