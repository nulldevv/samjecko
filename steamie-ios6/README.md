# Steamie

An independent Steam client with a classic iOS 6 interface. Legacy armv7 packages target jailbroken iOS 5–10; a separate arm64 build targets iOS 14+. English and Czech, dark appearance by default, manual light mode, rounded icon.

## Features in 0.2.x

* Store sections for deals, new releases, popular and upcoming games; search, genre/tag browsing, price/platform filters, regional prices and editions.
* Full descriptions and requirements, platform/controller/Steam Deck information, screenshot gallery with zoom, compatible full MP4 trailers, ratings, review filters and pagination, news and patch notes.
* Owned library, playtime statistics, recent/pinned games, local collections, cover grid/list layouts, account-separated offline library/details cache and private game notes.
* Steam Guard QR sign-in and keychain credentials, multiple-account UI, real online Steam wishlist, account cart, and official checkout links/QR codes for a current browser or phone.
* Friends and presence, exact SteamID/profile/vanity lookup, library comparisons, friend activity, profile avatar/level/badges and comments, DM history/composition and direct Steam group-chat transport.
* Data Saver, automatic-image loading control, bounded image cache, cache management, free-storage display and opt-in wishlist sale checks when the app is opened/active.

No API key or developer-operated helper server is needed. Credentials stay in the device keychain; checkout QR codes contain only an official public URL. PC streaming/Steam Link is not implemented. Sunshine/Apollo code and permission metadata are absent.

## Verification and limits

The final test phase used an iPad 2 running iOS 6.1.3. The signed-in account loaded 62 games, 18 friends and 14 wishlist items. Read/service checks, UI checks, gallery navigation, compatible trailer playback, review filtering, friend library comparison, collection CRUD, local persistence, grid/list layout and reversible online wishlist/cart changes were exercised. See [IMPLEMENTATION.md](IMPLEMENTATION.md) and [VERIFICATION.json](VERIFICATION.json) for exact coverage and compiled build identity.

Outgoing messages to other people and public comment submission were not sent automatically. The test account has no group chats, so live group message history/sending remains unverified. These are implemented clients, not a claim that every account permission or Steam restriction has been tested. Token renewal, a second account and the arm64 package still need device verification.

Sale alerts require opening/using Steamie; there is no background push service. Price/platform filters apply to loaded results; review playtime sorting applies to the loaded page. Some current Steam trailers have no legacy-compatible MP4. The legacy system video player is required. Payment is completed on the official Steam site; the QR supports handing checkout to a modern phone. Access to other users' libraries, comments and activity follows Steam privacy rules.

## Build and source

Primary protocol references: [Valve review API](https://partner.steamgames.com/doc/webapi/IUserReviewsService), [Valve protobuf layouts](https://github.com/SteamDatabase/Protobufs), [node-steam-user](https://github.com/DoctorMcKay/node-steam-user), [node-steamcommunity](https://github.com/DoctorMcKay/node-steamcommunity). Transport, bounded protobuf codec and native interface are implemented in this repository.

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
