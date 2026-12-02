# Source-only proxy and tooling

This publication contains our Python compatibility proxy and patching scripts,
not the source code or binary of NASA's original application. Original app
bundles, decrypted executables, IPA/DEB packages, extracted SQLite data and
third-party images are intentionally excluded. MIT covers only our code.

## Run the proxy locally

Use Python 3.12, create a virtual environment, install `requests` and `Pillow`,
then run `python proxy/nasa_proxy.py`. Configure NASA_HOST, NASA_PORT,
NASA_CACHE and NASA_YT_HELPER for your own environment. The nginx and Compose
files are deployment examples; change hostnames before deploying publicly.

`proxy/assets/` is a placeholder. Supply icons/media you have permission to
redistribute under `proxy/assets/icons/`. Missing original assets are not
included in the MIT grant. Video playback can require a separately configured
YouTube helper. This migration does not verify upstream service availability.

## Patch and package your own copy

The PowerShell helpers expect your own legally obtained compatible NASA 3.12
app under `build/NASA.app`. They do not download the original application.
Provide any data files expected under `packaging/` from your own authorized
inputs. See script parameters before running. Set tools/local.json with your
own server host, user, key and remote paths. Review pi-install.sh as well:
it is a system-changing deployment example and its user/path placeholders
must be configured before execution.

No Theos build or iOS SDK is needed to run the Python proxy. The app-packaging
helpers separately require their documented signing/package tools.
This migration did not deploy this proxy, rebuild an app, or device-test it.
