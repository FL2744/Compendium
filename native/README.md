# Compendium native app

SwiftUI/AppKit interface with the repository's Python engine. Apple silicon, macOS 15+. The distribution bundles Python; end users need no Python installation.

## Build

Install Xcode with the macOS SDK and command-line tools. Create `.venv` in this directory with a portable Python 3.13 whose deployment target is macOS 15 or earlier. Avoid a Homebrew interpreter built exclusively for a newer macOS version.

```sh
/path/to/portable/python3.13 -m venv native/.venv
native/.venv/bin/pip install -r native/engine/requirements-lock.txt
native/scripts/build.sh
```

The script builds the Python executable, compiles the Swift app and native icon, and assembles `native/dist/Compendium.app` with an ad-hoc signature. Icon compilation requires Xcode's `actool`. All paths are resolved from the repository.

## Verify and release

```sh
native/.venv/bin/python -m unittest discover -s tests
(cd native && swift test)
export SIGNING_IDENTITY='Developer ID Application: YOUR NAME (TEAMID)'
export NOTARY_PROFILE='YOUR_NOTARYTOOL_PROFILE'
native/scripts/release.sh
```

Release tooling audits every nested Mach-O deployment target and arm64 slice, signs nested code and the bundle with hardened runtime, submits to notarization, staples the accepted ticket, checks Gatekeeper, and creates a ZIP and checksum file under `native/release/`. Apple signing credentials are separate from the app's user-supplied model credentials.

The app's optional credential file is `~/.compendium-credentials.json`. Do not commit credentials, private projects, build products, or signing material.
