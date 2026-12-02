# CraftGuide (iOS 6)

Complete offline Minecraft Crafting & Survival Guide for iOS 5.0 - 10.3 (armv7).

## Features
- **Crafting Guide**: 45+ classic recipes with interactive 3x3 crafting grid table display.
- **Mobs Guide**: Hostile, neutral, passive, and boss mobs with HP hearts, attack damage, loot drops, and behaviors.
- **Blocks & Items**: Mining tools, hardness, blast resistance, and special attributes.
- **Brewing Stand Guide**: Complete potion tree (Awkward potion, tier II glowstone, redstone extensions, splash gunpowder).
- **Offline & Instant**: 100% self-contained database, fast real-time search.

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
