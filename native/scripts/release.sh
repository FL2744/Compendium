#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
: "${SIGNING_IDENTITY:?Set your Developer ID Application identity}"
: "${NOTARY_PROFILE:?Set your notarytool profile name}"
mkdir -p release
python3 scripts/sign-release.py
ditto -c -k --sequesterRsrc --keepParent dist/Compendium.app release/Compendium-submit.zip
xcrun notarytool submit release/Compendium-submit.zip --keychain-profile "$NOTARY_PROFILE" --wait --output-format json > release/notarization.json
python3 -c 'import json; assert json.load(open("release/notarization.json"))["status"] == "Accepted"'
xcrun stapler staple dist/Compendium.app
xcrun stapler validate dist/Compendium.app
codesign --verify --deep --strict dist/Compendium.app
spctl --assess --type execute --verbose=2 dist/Compendium.app
ditto -c -k --sequesterRsrc --keepParent dist/Compendium.app release/Compendium-0.1.2-macOS-arm64.zip
(cd release && shasum -a 256 Compendium-0.1.2-macOS-arm64.zip > SHA256SUMS.txt)
