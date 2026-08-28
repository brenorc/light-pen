#!/usr/bin/env bash
# Packages a proper "Light Pen.app" bundle from the SwiftPM build product,
# so the app can be launched from Spotlight/Finder and registered as a
# login item (SMAppService.mainApp, used by the "Launch at Login" menu
# toggle, only works from inside a real .app bundle — a loose `swift run`
# binary has no bundle identity to register).
set -euo pipefail
cd "$(dirname "$0")/.."

APP_NAME="Light Pen"       # display name / bundle folder name
EXEC_NAME="LightPen"       # binary name (matches the Package.swift target)
BUNDLE_ID="com.brenorc.lightpen"
APP_DIR="build/${APP_NAME}.app"

echo "Building release binary..."
swift build -c release

echo "Rendering app icon..."
ICONSET="build/AppIcon.iconset"
rm -rf "$ICONSET" "build/AppIcon.icns"
mkdir -p "$ICONSET"
swift scripts/generate_icon.swift "build/icon-1024.png"
for size in 16 32 64 128 256 512; do
    sips -z "$size" "$size" "build/icon-1024.png" --out "$ICONSET/icon_${size}x${size}.png" >/dev/null
    double=$((size * 2))
    sips -z "$double" "$double" "build/icon-1024.png" --out "$ICONSET/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns "$ICONSET" -o "build/AppIcon.icns"

echo "Assembling ${APP_DIR}..."
rm -rf "$APP_DIR"
mkdir -p "$APP_DIR/Contents/MacOS" "$APP_DIR/Contents/Resources"
cp ".build/release/${EXEC_NAME}" "$APP_DIR/Contents/MacOS/${EXEC_NAME}"
cp "build/AppIcon.icns" "$APP_DIR/Contents/Resources/AppIcon.icns"

cat > "$APP_DIR/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key>
    <string>${APP_NAME}</string>
    <key>CFBundleDisplayName</key>
    <string>${APP_NAME}</string>
    <key>CFBundleIdentifier</key>
    <string>${BUNDLE_ID}</string>
    <key>CFBundleExecutable</key>
    <string>${EXEC_NAME}</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSUIElement</key>
    <true/>
    <key>LSMinimumSystemVersion</key>
    <string>13.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
</dict>
</plist>
PLIST

# Ad-hoc sign so Gatekeeper/SMAppService treat it as a stable, consistent
# app identity across rebuilds (unsigned apps get a new identity each time,
# which breaks login-item registration and re-triggers permission prompts).
codesign --force --deep --sign - "$APP_DIR" >/dev/null

echo "Built ${APP_DIR}"
echo
echo "Install it:"
echo "  rm -rf \"/Applications/${APP_NAME}.app\" && cp -R \"${APP_DIR}\" /Applications/"
