# Torrenter Technical Implementation & Architecture

## Overview
Torrenter is a native BitTorrent client for iOS 5.0–10.3 (`armv7`) and iOS 14–17 (`arm64`), designed with the skeuomorphic iOS 6 interface aesthetic and inspired by the LibreTorrent client.

## Component Architecture

```
                    +---------------------------+
                    |       TRAppDelegate       |
                    +-------------+-------------+
                                  |
            +---------------------+---------------------+
            |                                           |
+-----------v-----------+                   +-----------v-----------+
|   TRTabBarController  |                   |   TRTorrentManager    |
| (Torrents, Downloads, |                   | (Coordinator, State,  |
|       Settings)       |                   |   Task Queues, I/O)   |
+-----------+-----------+                   +-----+-----------+-----+
            |                                     |           |
            v                                     v           v
+-----------------------+           +-------------+--+     +--+----------------+
|      UI Subsystem     |           | TRTrackerClient|     |  TRDiskManager    |
| - TRTorrentListVC     |           | (HTTP/S & UDP) |     | (Piece write/read,|
| - TRTorrentDetailVC   |           +----------------+     |  SHA-1 verify)    |
| - TRAddTorrentVC      |                         |        +-------------------+
| - TRFilesVC           |                         v
| - TRTrackersVC        |           +----------------+
| - TRPeersVC           |           |   TRPeerWire   |
| - TRPiecesView        |           | (BEP 3 Sockets)|
| - TRTheme (Skeuo)     |           +----------------+
+-----------------------+
```

### 1. Bencode Codec (`TRBencode.h` & `TRBencode.m`)
- Recursive descent decoder processing standard Bencode tokens: integers (`i...e`), byte strings (`<len>:<data>`), lists (`l...e`), and dictionaries (`d...e`).
- Specialized `extractRawDictionaryValueForKey:` finds and slices the original, un-decoded byte range for the `info` dictionary. This prevents key re-ordering or UTF-8 re-encoding mutations that would invalidate the SHA-1 info-hash calculation.

### 2. Tracker Subsystem (`TRTrackerClient.h` & `TRTrackerClient.m`)
- **HTTP / HTTPS Trackers (BEP 3)**: Communicates through `TRHTTPRequest` backed by `TRTLSSocket` (Mbed TLS 3.6.7). Connects to modern TLS 1.2+ endpoints with AEAD ciphers that fail under stock iOS 6 `SecureTransport`. Uses custom URL binary percent escaping for raw 20-byte `info_hash` and `peer_id`.
- **UDP Trackers (BEP 15)**: Connects using asynchronous BSD `SOCK_DGRAM` sockets. Implements the two-step protocol:
  1. Connection handshake with magic protocol identifier `0x41727101980` -> receives 64-bit `connection_id`.
  2. Announce request with 64-bit Big-Endian integers for bytes downloaded, left, and uploaded -> receives interval, seeders, leechers, and compact binary peer lists.
- Decodes compact 6-byte IPv4 peer descriptors (`4 bytes IP + 2 bytes port`).

### 3. Peer Wire Protocol (`TRPeerWire.h` & `TRPeerWire.m`)
- Managed TCP client connection run in a dedicated background POSIX thread with `poll()` multiplexing.
- 68-byte BitTorrent handshake with BEP 10 extension bit `(handshake[25] |= 0x10)`.
- Client ID detection parser recognizing LibreTorrent (`-LT`), qBittorrent (`-qB`), uTorrent (`-UT`), Torrenter (`-TR`), Deluge (`-DE`), and Vuze (`-AZ`).
- State machine tracking `peerChoking`, `peerInterested`, `isChoked`, `isInterested`.
- Handles bitfield parsing, block requests (16,384-byte standard sub-pieces), and incoming piece payload delivery.

### 4. Disk & Piece Storage (`TRDiskManager.h` & `TRDiskManager.m`)
- Handles storage mapping for both single-file and multi-file torrents.
- Writes piece blocks at global byte offsets: translates global offset `(pieceIndex * pieceLength + offset)` across one or more physical files.
- Computes on-disk SHA-1 digests using Apple CommonCrypto `CC_SHA1` and compares against `torrent.pieceHashes`.
- Asynchronous recheck utility (`verifyAllPiecesForTorrent:`) with background progress reporting.

### 5. Piece Picker (`TRPiecePicker.h` & `TRPiecePicker.m`)
- **Sequential Mode**: Prioritizes lowest incomplete piece indices first. Prepares continuous data streams for in-app media playback (`MPMoviePlayerViewController`).
- **Rarest-First Mode**: Balances piece distribution across the swarm.

### 6. Background Keepalive & Power Management (`TRBackgroundManager.h` & `TRBackgroundManager.m`)
- iOS aggressively freezes sockets in background. Torrenter starts an audio session with `AVAudioSessionCategoryPlayback` playing an infinite, silent 8kHz 8-bit WAV loop.
- Paired with `UIBackgroundTaskIdentifier` to preserve CPU execution time on locked screens.
- Local notifications via `UILocalNotification` alert the user upon download completion.

### 7. Skeuomorphic iOS 6 UI Subsystem (`TRTheme.h` & `TRTheme.m`)
- Custom CoreGraphics rendering for glossy, striped progress bars with specular top highlights and Charli XCX "Brat" acid lime green palette (`#8ACE00`).
- Status pills with embossed text and inner bezel borders.
- Programmatic vector tab bar icons (Tray arrow, Folder, Gear).
- Dynamic Dark Mode and Light Mode switching with notification dispatch.

## Verification

Run hardware self-tests:
```bash
# On device / SSH terminal:
/Applications/Torrenter.app/Torrenter --test
```
Verifies:
1. Foundation categories and subscripting compatibility.
2. Bencode codec roundtrip encoding and decoding.
3. Magnet link parsing (40-char hex and 32-char Base32).
4. SHA-1 CommonCrypto hashing.
5. Sequential and rarest-first piece picker logic.
