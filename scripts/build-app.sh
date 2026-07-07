#!/bin/zsh
# Builds Pody and wraps it in a proper macOS .app bundle.
set -euo pipefail
cd "$(dirname "$0")/.."

CONFIG="${1:-release}"
[[ "$CONFIG" == "install" ]] && CONFIG="release"
swift build -c "$CONFIG"

APP="build/Pody.app"
BIN=".build/$CONFIG/Pody"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/Pody"
cp Resources/Pody.icns "$APP/Contents/Resources/Pody.icns"

cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key><string>Pody</string>
    <key>CFBundleIdentifier</key><string>io.bequant.pody</string>
    <key>CFBundleName</key><string>Pody</string>
    <key>CFBundleDisplayName</key><string>Pody</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleIconFile</key><string>Pody</string>
    <key>CFBundleShortVersionString</key><string>1.0</string>
    <key>CFBundleVersion</key><string>1</string>
    <key>LSMinimumSystemVersion</key><string>15.0</string>
    <key>LSApplicationCategoryType</key><string>public.app-category.entertainment</string>
    <key>NSHighResolutionCapable</key><true/>
    <key>NSAppTransportSecurity</key>
    <dict>
        <!-- Many podcast feeds and enclosures are still plain http. -->
        <key>NSAllowsArbitraryLoads</key><true/>
    </dict>
</dict>
</plist>
PLIST

codesign --force -s - "$APP"
echo "Built $APP"

# ./scripts/build-app.sh [config] install  -> copy to /Applications
if [[ "${2:-}" == "install" || "${1:-}" == "install" ]]; then
    DEST="/Applications/Pody.app"
    if [[ ! -w /Applications ]]; then
        DEST="$HOME/Applications/Pody.app"
        mkdir -p "$HOME/Applications"
    fi
    rm -rf "$DEST"
    cp -R "$APP" "$DEST"
    echo "Installed $DEST"
else
    echo "Run with: open $APP"
fi
