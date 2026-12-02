# TimeTable

Public transport for jailbroken iOS 6 (universal, iPad and iPhone), **anywhere in the world**: live departures with
delays, platforms and cancellations, journey planning, stops near you and favourites. English and Czech.

## What it does

- **Stops**: search any stop or station worldwide, stops near you (GPS), favourites (swipe to remove).
- **Departure board**: the next departures with the line colour as the operator defines it, the platform, the delay in
  minutes (red) or "on time" (green) where the operator publishes real-time data, cancellations; refreshes every 30 s and
  by pulling down.
- **Journey planner**: from / to (stops, addresses or your current location), leave now / depart at / arrive by, up to 6
  connections with transfers, every leg with times, platforms and delays.

## How it works

- Data: [Transitous](https://transitous.org) (the open MOTIS router): GTFS timetables and GTFS-RT real-time feeds of
  operators in many countries, no account or key. Geocoding `/api/v1/geocode`, nearby stops `/api/v1/map/stops`,
  departures `/api/v5/stoptimes`, journeys `/api/v5/plan`.
- Its own TLS (Mbed TLS) and HTTP stack (shared with the other apps), as iOS 6 cannot talk to today's servers.

## Building

Theos on GitHub Actions (`.github/workflows/build.yml`): armv7 for iOS 6; the IPA and the .deb land in the rolling
`ci-build` prerelease. `tools/gh-push.ps1` pushes without a local git, `tools/gh-build.ps1` waits for the build and installs
it (`tools/local.json` holds the repository, the token and the device addresses; it never leaves the machine).

TimeTable is an unofficial app, not made or endorsed by any transport operator. Be kind to the free Transitous service.

## Public source snapshot

Current sanitized local source snapshot, without private Git history, device configuration, credentials or compiled packages. Original local files are unchanged.

### Local builds (Linux / WSL)

Install Theos and a compatible iOS cross-toolchain. Supply SDK 6.1 for the classic build from a source you are entitled to use. SDKs are not bundled. Deployment targets are defined in the Makefile.

```sh
export THEOS=/path/to/theos
make clean package FINALPACKAGE=1
```

Packages are written to `packages/`. Set your own `THEOS_DEVICE_IP` explicitly for installation.

See [BUILD-LOCAL.md](BUILD-LOCAL.md) for required dependency preparation before running make.
