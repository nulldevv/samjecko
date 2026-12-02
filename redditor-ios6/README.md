# Redditor (iOS 6)

Classic Alien Blue-inspired Reddit client for iOS 5.0 - 10.3 (armv7).

## Features
- **Subreddit Browsing**: Browse default feeds (r/popular, r/all, r/technology, r/apple, r/LegacyJailbreak) or enter any custom subreddit.
- **Sorting**: Hot, New, Top feed filters.
- **Detailed Post Viewer**: Read full selftext submissions, open linked articles directly in Safari.
- **Discussion Threads**: View indented hierarchical comment trees with scores and author tags.
- **Modern Backend Integration**: Works with open Redlib / Libreddit instances and official Reddit JSON feeds.

## Building
```bash
export THEOS=~/ios6dev/theos
make package FINALPACKAGE=1
```

## Public source snapshot

Current sanitized local source snapshot, without private Git history, device configuration, credentials or compiled packages. Original local files are unchanged.

### Local builds (Linux / WSL)

Install Theos and a compatible iOS cross-toolchain. Supply SDK 9.3 for the classic build from a source you are entitled to use. SDKs are not bundled. Deployment targets are defined in the Makefile.

```sh
export THEOS=/path/to/theos
make clean package FINALPACKAGE=1
```

Packages are written to `packages/`. Set your own `THEOS_DEVICE_IP` explicitly for installation.

See [BUILD-LOCAL.md](BUILD-LOCAL.md) for required dependency preparation before running make.
