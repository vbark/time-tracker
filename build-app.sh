#!/bin/bash
set -e

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$SCRIPT_DIR"

APP_DIR="build/Time Tracker.app"
CONTENTS="$APP_DIR/Contents"
MACOS="$CONTENTS/MacOS"
RESOURCES="$CONTENTS/Resources"

# SwiftUI's macros and actool ship with Xcode, not the Command Line Tools. If the
# active developer directory is the Command Line Tools, build with Xcode instead
# (for this script only; xcode-select is left alone).
if [ -z "${DEVELOPER_DIR:-}" ] \
    && [[ "$(xcode-select -p 2>/dev/null)" == *CommandLineTools* ]] \
    && [ -d /Applications/Xcode.app/Contents/Developer ]; then
    export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
    echo "Using Xcode toolchain at $DEVELOPER_DIR"
fi

echo "Building release binary..."
swift build -c release
BIN_DIR="$(swift build -c release --show-bin-path)"

echo "Creating .app bundle..."
rm -rf "$APP_DIR"
mkdir -p "$MACOS" "$RESOURCES"

cp "$BIN_DIR/TimeTracker" "$MACOS/TimeTracker"

ICON_SRC="Resources/Assets.xcassets/AppIcon.appiconset/time-tracker.png"
if [ -f "$ICON_SRC" ]; then
    echo "Creating .icns from icon..."
    ICONSET_DIR=$(mktemp -d)/AppIcon.iconset
    mkdir -p "$ICONSET_DIR"
    sips -z 16 16     "$ICON_SRC" --out "$ICONSET_DIR/icon_16x16.png"      >/dev/null 2>&1
    sips -z 32 32     "$ICON_SRC" --out "$ICONSET_DIR/icon_16x16@2x.png"   >/dev/null 2>&1
    sips -z 32 32     "$ICON_SRC" --out "$ICONSET_DIR/icon_32x32.png"      >/dev/null 2>&1
    sips -z 64 64     "$ICON_SRC" --out "$ICONSET_DIR/icon_32x32@2x.png"   >/dev/null 2>&1
    sips -z 128 128   "$ICON_SRC" --out "$ICONSET_DIR/icon_128x128.png"    >/dev/null 2>&1
    sips -z 256 256   "$ICON_SRC" --out "$ICONSET_DIR/icon_128x128@2x.png" >/dev/null 2>&1
    sips -z 256 256   "$ICON_SRC" --out "$ICONSET_DIR/icon_256x256.png"    >/dev/null 2>&1
    sips -z 512 512   "$ICON_SRC" --out "$ICONSET_DIR/icon_256x256@2x.png" >/dev/null 2>&1
    sips -z 512 512   "$ICON_SRC" --out "$ICONSET_DIR/icon_512x512.png"    >/dev/null 2>&1
    sips -z 1024 1024 "$ICON_SRC" --out "$ICONSET_DIR/icon_512x512@2x.png" >/dev/null 2>&1
    iconutil -c icns "$ICONSET_DIR" -o "$RESOURCES/AppIcon.icns"
    rm -rf "$(dirname "$ICONSET_DIR")"
    echo "Icon created."

    # Also compile asset catalog for CFBundleIconName support
    if command -v actool >/dev/null 2>&1; then
        echo "Compiling asset catalog..."
        actool Resources/Assets.xcassets \
            --compile "$RESOURCES" \
            --platform macosx \
            --minimum-deployment-target 15.0 \
            --app-icon AppIcon \
            --output-partial-info-plist /tmp/actool-partial.plist \
            >/dev/null 2>&1 || true
    fi
else
    echo "Warning: No icon source found at $ICON_SRC"
fi

cat > "$CONTENTS/Info.plist" << 'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key>
    <string>Time Tracker</string>
    <key>CFBundleDisplayName</key>
    <string>Time Tracker</string>
    <key>CFBundleIdentifier</key>
    <string>com.victor.timetracker</string>
    <key>CFBundleVersion</key>
    <string>3</string>
    <key>CFBundleShortVersionString</key>
    <string>1.2.0</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleExecutable</key>
    <string>TimeTracker</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIconName</key>
    <string>AppIcon</string>
    <key>LSMinimumSystemVersion</key>
    <string>15.0</string>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
    <key>NSHighResolutionCapable</key>
    <true/>
</dict>
</plist>
PLIST

# Flush icon cache so macOS picks up the new icon
echo "Flushing icon cache..."
sudo rm -rf /Library/Caches/com.apple.iconservices.store 2>/dev/null || true
killall Finder 2>/dev/null || true
killall Dock 2>/dev/null || true

echo "Done! App bundle at: $SCRIPT_DIR/$APP_DIR"
echo ""
echo "To install to Applications:"
echo "  cp -R \"$SCRIPT_DIR/$APP_DIR\" /Applications/"
echo ""
echo "To launch now:"
echo "  open \"$SCRIPT_DIR/$APP_DIR\""
