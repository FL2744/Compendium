#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
ROOT="$PWD"
PYTHON_BIN="${PYTHON_BIN:-$ROOT/.venv/bin/python}"
mkdir -p build/native-icon dist
"$PYTHON_BIN" -m PyInstaller --noconfirm --clean --onedir --name compendium-engine \
 --distpath "$ROOT/build/engine-dist" --workpath "$ROOT/build/pyinstaller" --specpath "$ROOT/build" \
 --paths "$ROOT/.." --collect-all ddgs --collect-all docx --collect-all jsonschema_specifications --collect-all certifi \
 "$ROOT/engine/bridge.py"
swift build -c release
xcrun actool "$ROOT/Assets/Compendium.icon" --compile "$ROOT/build/native-icon" --platform macosx --minimum-deployment-target 15.0 --app-icon Compendium --output-partial-info-plist "$ROOT/build/native-icon/Info.plist"
APP="$ROOT/dist/Compendium.app"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp .build/release/Compendium "$APP/Contents/MacOS/Compendium"
cp build/native-icon/Assets.car build/native-icon/Compendium.icns "$APP/Contents/Resources/"
cp Assets/Compendium.icon/Assets/Owl.png "$APP/Contents/Resources/Owl.png"
rm -rf "$APP/Contents/Resources/engine"
ditto build/engine-dist/compendium-engine "$APP/Contents/Resources/engine"
cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleName</key><string>Compendium</string>
<key>CFBundleDisplayName</key><string>Compendium</string>
<key>CFBundleIdentifier</key><string>edu.vt.compendium</string>
<key>CFBundleIconFile</key><string>Compendium</string>
<key>CFBundleIconName</key><string>Compendium</string>
<key>CFBundleExecutable</key><string>Compendium</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>0.1.2</string>
<key>CFBundleVersion</key><string>3</string>
<key>LSMinimumSystemVersion</key><string>15.0</string>
<key>NSHighResolutionCapable</key><true/>
<key>NSPrincipalClass</key><string>NSApplication</string>
</dict></plist>
PLIST
codesign --force --deep --sign - "$APP"
