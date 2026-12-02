# OGrind for iOS 5–10

Native Objective-C client designed for legacy iOS devices (**iOS 5.0 through iOS 10.3.4**, `armv7`), pairing a classic skeuomorphic iOS 6 dark-obsidian and amber-gold interface with an embedded **Mbed TLS 3.6.7** TLS 1.3 networking stack.

## Key Features

- **Modern TLS 1.3 + Conscrypt-compatible Hello**: Embedded `libmbedtls_ios6.a` bypasses iOS 5–10 system TLS obsolescence (`CFStream`/SecureTransport TLS 1.0–1.2 limits) and Cloudflare JA3 rejections.
- **Flexible Sign-In (including Google OAuth)**:
  - **Wi-Fi Handoff + QR Code**: Built-in local LAN HTTP receiver + QR generator (`8787`) so any modern phone/desktop can complete modern OAuth challenges and deliver the token directly over local Wi-Fi.
  - **In-App `UIWebView` Protocol Relay**: Custom `NSURLProtocol` over Mbed TLS stripping `X-Requested-With`, spoofing desktop Safari, persisting cookies, and capturing `storagerelay://` / `postMessage` tokens.
  - **Device Code Flow**: `google.com/device` 8-character TV flow polling.
  - **Email & Token/JWT Import + Offline Demo Mode**: Direct email sign-in, session JWT/`authToken` import, and a built-in Demo Mode.
- **Full Open Grind Feature Parity**:
  - **Browse Grid & Filters**: Multi-column `UITableView` grid (compatible back to iOS 5.0 without `UICollectionView`), quick filter chips, full filter sheet, Open-by-ID, `MapKit` explore teleport + place search + raw Geohash entry.
  - **Right Now Feed**: Nearby short-lived Right Now feed (`/v6/rightnow/feed`), Hosting filter, viewer count, discreet post support, create/edit/end own Right Now post, and post reporting.
  - **Profiles & Pager**: Swipable full-resolution gallery, `◀`/`▶` browse-order pager, Photo Reply, detailed attributes, active Right Now banner, private Favorite Notes (`GET`/`PUT`), Taps (`Friendly` / `Hot` / `Looking`), Favorites, Album Sharing, Block/Hide, Report, and optional Anonymous View suppression.
  - **Realtime Chat & Media**: RFC 6455 WebSocket (`permessage-deflate` fallback + 10s heartbeat), inbox filters (`All`/`Unread`/`Online`/`Favs`) + bulk delete, normal & expiring 1-view photos, Previous Uploads Drawer, GIPHY search/trending GIFs, inline Album sharing, location cards, replies, integer reactions, and unsend/delete.
  - **Interests, Albums & Settings**: Received Taps, Viewed Me, Personal & Shared Albums (rename, share, unshare, delete, react & reply to shared items), full Profile Editor (all attributes, handles, toggles, photo upload), Blocked/Hidden lists management, Account Privacy prefs (`/v3/me/prefs/settings`), Honduras/Nigeria bypass geohash, rotatable `L-Device-Info`, and TLS diagnostics.

## Legal Notice

OGrind is an independent, unofficial open-source project released under the MIT License (`LICENSE`). It is **not affiliated with, endorsed by, sponsored by, or connected to any commercial social network or third-party service**. No third-party trademarks, icons, or proprietary assets are included. See `THIRD-PARTY-NOTICES.md` for details.
