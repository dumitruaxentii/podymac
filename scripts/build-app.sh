#!/bin/zsh
# Builds PodyMac and wraps it in a proper macOS .app bundle.
set -euo pipefail
cd "$(dirname "$0")/.."

CONFIG="${1:-release}"
[[ "$CONFIG" == "install" ]] && CONFIG="release"
swift build -c "$CONFIG"

APP_NAME="${APP_NAME:-PodyMac}"
BUNDLE_ID="${BUNDLE_ID:-io.bequant.podymac}"
APP_VERSION="${APP_VERSION:-1.0}"
BUILD_NUMBER="${BUILD_NUMBER:-1}"
MIN_MACOS="${MIN_MACOS:-15.0}"

APP="build/$APP_NAME.app"
BIN=".build/$CONFIG/PodyMac"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/$APP_NAME"
cp Resources/PodyMac.icns "$APP/Contents/Resources/$APP_NAME.icns"

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key><string>$APP_NAME</string>
    <key>CFBundleIdentifier</key><string>$BUNDLE_ID</string>
    <key>CFBundleName</key><string>$APP_NAME</string>
    <key>CFBundleDisplayName</key><string>$APP_NAME</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleIconFile</key><string>$APP_NAME</string>
    <key>CFBundleShortVersionString</key><string>$APP_VERSION</string>
    <key>CFBundleVersion</key><string>$BUILD_NUMBER</string>
    <key>LSMinimumSystemVersion</key><string>$MIN_MACOS</string>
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
    DEST="/Applications/$APP_NAME.app"
    if [[ ! -w /Applications ]]; then
        DEST="$HOME/Applications/$APP_NAME.app"
        mkdir -p "$HOME/Applications"
    fi
    rm -rf "$DEST"
    cp -R "$APP" "$DEST"
    echo "Installed $DEST"
else
    echo "Run with: open $APP"
fi
