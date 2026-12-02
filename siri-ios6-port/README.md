# Siri iOS 6 port: source-only research tools

This repository preserves the project's own bootstrap source, patching scripts
and historical inspection experiments. It does **not** contain Apple's Siri
implementation, frameworks, assistants, firmware, shared caches, extracted
device files, decrypted images or installable packages.

It is not a standalone replacement for Siri and is not a ready-to-install port.
Most scripts require external inputs from a device/firmware you are entitled to
use and assume specific iOS versions, addresses, layouts or file names. The many
alternative patches are preserved for research; they are not an ordered build
recipe. No installation, account use or device testing was performed by migration.

## Contents

- `SiriBootstrap.c` and `SiriBootstrap.m`: alternative native bootstrap sources.
- `build_*.py`, `build_aui_v2.js`, `patch_*.py`: experimental local-file processing.
- `check_*`, `inspect_*`, `find_*`, `.cy` files: historical inspection helpers.
- `build_package.py`: historical packaging logic that requires external inputs;
  its presence grants no rights to distribute the resulting third-party files.

Read each script before use. The source export replaces developer-specific paths
with `/path/to/...` or `C:\path\to\...` placeholders. Configure copies locally.
Some scripts modify or replace their output directory, some act on a connected
device, and some require an interactive Cycript session. Do not run the whole
directory as a test suite. No private transcripts or cryptographic keys are bundled.

## Tools

Python scripts are a mixture of Python 3 and historical Python 2 syntax. In the migration syntax check, 83 files parsed under Python 3; 41 had pre-existing parse errors consistent with legacy syntax and were preserved without conversion. These scripts were not executed. Use Node.js for JavaScript tools and PowerShell for
the optional decryption helper. Native experiments require a compatible iOS
cross-toolchain, independently obtained SDK and MobileSubstrate headers/runtime.
The Cycript commands require a separately installed compatible Cycript environment.
External-input paths must be configured before any processing or packaging.

`decrypt.ps1` takes its input path, output path and a locally supplied key as
parameters; the historical embedded key was removed. `find_build.js` and
`find_compile.js` take a local transcript path rather than referring to private
agent records. Never commit those transcripts, keys or generated outputs.

## License and contributions

MIT covers the original source tooling only. See THIRD-PARTY-NOTICES.md for scope.
Apple's files and trademarks are not licensed by this project. This is an
independent research project without Apple affiliation or endorsement.

Submit pull requests with actual validation results and the affected input version.
Forgejo Actions is disabled; only the maintainer can merge to protected main.

The metadata updater add_to_repo_data.py requires CYDIA_DATA_JSON to point to a local repository data.json; it was not run during migration.

## Public source snapshot

Current sanitized local source snapshot, without private Git history, device configuration, credentials or compiled packages. Original local files are unchanged.

### Source-only research tools

See the setup and external-input requirements above. This is not a standalone Theos app.
