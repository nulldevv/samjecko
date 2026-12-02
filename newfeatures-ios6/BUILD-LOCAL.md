# Local source build

This repository preserves the modular iOS 6 tweak, preference bundle, auxiliary
touch tools and historical development scripts. It is not a newly tested release.
Screenshots, crash/test output and compiled packages are excluded. Public copies
of diagnostic scripts have placeholder paths, device names and passwords; review
and configure them before use. Their presence is not a claim that each experiment
works. The main tweak build does not require running these diagnostic scripts.

Install Theos and a compatible Linux iOS toolchain in Linux / WSL. Supply an
appropriately obtained iOS 6.1 SDK separately. The main Makefile targets armv7
and iOS 6.0. Set THEOS and run:

```sh
export THEOS=/path/to/theos
make clean package FINALPACKAGE=1
```

The target device needs MobileSubstrate and PreferenceLoader as declared in
control. The preference bundle uses the system Preferences framework. The three
auxiliary directories iostouchtool, iostouchtest and touchcli have their own
Makefiles and experimental use of private device APIs. They are not prerequisites
for the main tweak and were not rebuilt or tested during source migration.

The old root-level shell/Python/Expect scripts and scripts/*.ps1 contain historical
host/device setup assumptions. Placeholder values such as device.example.invalid,
/path/to/theos and CONFIGURE_LOCALLY must be replaced with your own local settings.
Do not commit a configured copy, screenshots, credentials or device logs.

Forgejo Actions is disabled. Submit pull requests describing changes and actual
validation; only the maintainer can merge to the protected main branch.
