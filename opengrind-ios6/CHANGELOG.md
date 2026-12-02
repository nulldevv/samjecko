# Changelog

## 0.2.0
- Renamed application and bundle ID to **OGrind** (`com.ios6.ogrind`).
- Added Right Now feed (`OGRightNowViewController`) with Nearest/Newest/Hosting filters, viewer count, active post creation/editing/ending, and reporting.
- Added Profile Pager (`◀`/`▶`), private Favorite Notes (`/v1/favorites/notes`), Profile Photo Reply (`ProfilePhotoReply`), and Profile Reporting (`/v3.1/flags`).
- Added Expiring Photo sending (`ExpiringImage`), Previous Uploads Drawer (`/v4/chat/media/drawer`), GIPHY GIF search/trending picker, inline Album sharing in chat, and Inbox bulk delete + Online filter.
- Added full Album editor (rename, share, unshare, delete media, drawer import, plus shared album reactions & replies).
- Added Blocked & Hidden profile lists with Unblock/Unhide, full-attribute Profile Editor, Account Privacy preferences (`/v3/me/prefs/settings`), Geohash teleport input, and Password Reset guidance.
- Resolved all UIKit enum conversion compiler warnings cleanly.

## 0.1.0
- Initial release for iOS 5.0–10.3.4 (`armv7`) with Mbed TLS 3.6.7 TLS 1.3 transport, 3-mode Google Sign-In, classic iOS 6 skeuomorphic dark obsidian + amber gold theme, Cascade grid, Location teleport, WebSocket chat, Taps & Albums.
