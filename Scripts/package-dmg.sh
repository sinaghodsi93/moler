#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_BUNDLE="$ROOT_DIR/build/Moler.app"
DMG_STAGING="$ROOT_DIR/build/dmg-staging"
DMG_OUTPUT="$HOME/Downloads/Moler-1.0.1-universal.dmg"
VOLUME_NAME="Install Moler"

if [[ ! -d "$APP_BUNDLE" ]]; then
    "$ROOT_DIR/Scripts/build-app.sh"
fi

echo "==> Preparing Universal DMG staging directory..."
rm -rf "$DMG_STAGING" "$DMG_OUTPUT" "$HOME/Downloads/Mole-1.0.0-arm64.dmg" "$HOME/Downloads/Moler-1.0.0-universal.dmg"
mkdir -p "$DMG_STAGING"

cp -R "$APP_BUNDLE" "$DMG_STAGING/Moler.app"
ln -s /Applications "$DMG_STAGING/Applications"

if [[ -f "$APP_BUNDLE/Contents/Resources/AppIcon.icns" ]]; then
    cp "$APP_BUNDLE/Contents/Resources/AppIcon.icns" "$DMG_STAGING/.VolumeIcon.icns"
fi

echo "==> Creating compressed Universal macOS DMG in ~/Downloads..."
hdiutil create \
    -volname "$VOLUME_NAME" \
    -srcfolder "$DMG_STAGING" \
    -ov \
    -format UDZO \
    -imagekey zlib-level=9 \
    "$DMG_OUTPUT"

rm -rf "$DMG_STAGING"
echo "==> Created Universal installable package: $DMG_OUTPUT"
