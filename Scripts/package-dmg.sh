#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_BUNDLE="$ROOT_DIR/build/Moler.app"
DMG_STAGING="$ROOT_DIR/build/dmg-staging"
DMG_BG_DIR="$ROOT_DIR/build/dmg-bg"
DMG_RW="$ROOT_DIR/build/Moler-rw.dmg"
VOLUME_NAME="Install Moler"

if [[ ! -d "$APP_BUNDLE" ]]; then
    "$ROOT_DIR/Scripts/build-app.sh"
fi

VERSION="$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$APP_BUNDLE/Contents/Info.plist" 2>/dev/null || echo "1.0.8")"
DMG_OUTPUT="$HOME/Downloads/Moler-${VERSION}-universal.dmg"

echo "==> Generating Retina HiDPI DMG installer artwork (v${VERSION})..."
rm -rf "$DMG_BG_DIR"
mkdir -p "$DMG_BG_DIR"
swift "$ROOT_DIR/Scripts/generate-dmg-bg.swift" "$DMG_BG_DIR" "v${VERSION}"
tiffutil -cathidpicheck "$DMG_BG_DIR/dmg-bg.png" "$DMG_BG_DIR/dmg-bg@2x.png" -out "$DMG_BG_DIR/background.tiff"

echo "==> Preparing Universal DMG staging directory..."
# Detach any previously mounted Install Moler volume cleanly
if [[ -d "/Volumes/$VOLUME_NAME" ]]; then
    hdiutil detach "/Volumes/$VOLUME_NAME" -quiet 2>/dev/null || hdiutil detach "/Volumes/$VOLUME_NAME" -force -quiet || true
fi

rm -rf "$DMG_STAGING" "$DMG_RW" "$DMG_OUTPUT" \
    "$HOME/Downloads/Mole-1.0.0-arm64.dmg" \
    "$HOME/Downloads/Moler-1.0.0-universal.dmg" \
    "$HOME/Downloads/Moler-1.0.1-universal.dmg" \
    "$HOME/Downloads/Moler-1.0.2-universal.dmg" \
    "$HOME/Downloads/Moler-1.0.3-universal.dmg" \
    "$HOME/Downloads/Moler-1.0.4-universal.dmg" \
    "$HOME/Downloads/Moler-1.0.5-universal.dmg" \
    "$HOME/Downloads/Moler-1.0.6-universal.dmg" \
    "$HOME/Downloads/Moler-1.0.7-universal.dmg"

mkdir -p "$DMG_STAGING/.background"
cp -R "$APP_BUNDLE" "$DMG_STAGING/Moler.app"
ln -s /Applications "$DMG_STAGING/Applications"
cp "$DMG_BG_DIR/background.tiff" "$DMG_STAGING/.background/background.tiff"

if [[ -f "$APP_BUNDLE/Contents/Resources/AppIcon.icns" ]]; then
    cp "$APP_BUNDLE/Contents/Resources/AppIcon.icns" "$DMG_STAGING/.VolumeIcon.icns"
fi

echo "==> Creating temporary read-write DMG for Finder window layout..."
hdiutil create \
    -volname "$VOLUME_NAME" \
    -srcfolder "$DMG_STAGING" \
    -ov \
    -fs HFS+ \
    -format UDRW \
    -size 80m \
    "$DMG_RW"

MOUNT_OUT="$(hdiutil attach -readwrite -noverify -noautoopen "$DMG_RW")"
DEVICE="$(echo "$MOUNT_OUT" | awk '/^\/dev\// {print $1; exit}')"
MOUNT_POINT="/Volumes/$VOLUME_NAME"

# Wait for volume mount
for _ in 1 2 3 4 5; do
    [[ -d "$MOUNT_POINT" ]] && break
    sleep 1
done

# Apply custom volume icon, hide .app extension on Moler, and hide .background folder
if command -v SetFile >/dev/null 2>&1; then
    SetFile -a C "$MOUNT_POINT" || true
    SetFile -a E "$MOUNT_POINT/Moler.app" || true
    SetFile -a V "$MOUNT_POINT/.background" || true
    SetFile -a V "$MOUNT_POINT/.VolumeIcon.icns" || true
fi

echo "==> Styling Finder installer window (660x440 HiDPI)..."
osascript << EOF
tell application "Finder"
    tell disk "$VOLUME_NAME"
        open
        delay 1
        set current view of container window to icon view
        set toolbar visible of container window to false
        set statusbar visible of container window to false
        set the bounds of container window to {240, 140, 900, 610}
        set viewOptions to the icon view options of container window
        set arrangement of viewOptions to not arranged
        set icon size of viewOptions to 112
        set text size of viewOptions to 13
        set background color of viewOptions to {1542, 2570, 4626}
        set background picture of viewOptions to file ".background:background.tiff"
        set position of item "Moler.app" of container window to {185, 192}
        set position of item "Applications" of container window to {475, 192}
        set extension hidden of item "Moler.app" to true
        set the bounds of container window to {240, 140, 900, 610}
        update without registering applications
        delay 2
        close
        open
        delay 1
        set the bounds of container window to {240, 140, 900, 610}
        delay 1
        close
    end tell
end tell
EOF

# Remove Spotlight/fsevents clutter inside the DMG if created
rm -rf "$MOUNT_POINT/.fseventsd" "$MOUNT_POINT/.Trashes" 2>/dev/null || true
sync
sleep 1

echo "==> Detaching read-write DMG and compressing final UDZO image..."
hdiutil detach "$DEVICE" -quiet || hdiutil detach "$DEVICE" -force -quiet

hdiutil convert \
    "$DMG_RW" \
    -format UDZO \
    -imagekey zlib-level=9 \
    -ov \
    -o "$DMG_OUTPUT"

hdiutil verify "$DMG_OUTPUT"

rm -rf "$DMG_STAGING" "$DMG_BG_DIR" "$DMG_RW"
echo "==> Created polished Universal installable DMG: $DMG_OUTPUT"
