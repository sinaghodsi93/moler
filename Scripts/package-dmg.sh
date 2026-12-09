#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_BUNDLE="$ROOT_DIR/build/Moler.app"
DMG_STAGING="$ROOT_DIR/build/dmg-staging"
DMG_OUTPUT="$HOME/Downloads/Moler-1.0.7-universal.dmg"
VOLUME_NAME="Install Moler"

if [[ ! -d "$APP_BUNDLE" ]]; then
    "$ROOT_DIR/Scripts/build-app.sh"
fi

echo "==> Preparing Universal DMG staging directory..."
rm -rf "$DMG_STAGING" "$DMG_OUTPUT" \
    "$HOME/Downloads/Mole-1.0.0-arm64.dmg" \
    "$HOME/Downloads/Moler-1.0.0-universal.dmg" \
    "$HOME/Downloads/Moler-1.0.1-universal.dmg" \
    "$HOME/Downloads/Moler-1.0.2-universal.dmg" \
    "$HOME/Downloads/Moler-1.0.3-universal.dmg" \
    "$HOME/Downloads/Moler-1.0.4-universal.dmg" \
    "$HOME/Downloads/Moler-1.0.5-universal.dmg" \
    "$HOME/Downloads/Moler-1.0.6-universal.dmg"
mkdir -p "$DMG_STAGING"

cp -R "$APP_BUNDLE" "$DMG_STAGING/Moler.app"
ln -s /Applications "$DMG_STAGING/Applications"

cat > "$DMG_STAGING/First Time Opening Moler.txt" << 'EOF'
Welcome to Moler (v1.0.7 Universal — Apple Silicon & Intel)
===========================================================

HOW TO INSTALL
--------------
1. Drag "Moler.app" into the "Applications" folder in this window.
2. Open Moler from your Applications folder or Spotlight (Cmd + Space).

Everything is built in — you do NOT need Homebrew or Terminal!


IF MACOS SHOWS A SECURITY WARNING ON FIRST OPEN
-----------------------------------------------
Moler is free, open-source software and is not notarized with a paid
Apple Developer account, so macOS may ask you to confirm opening it
the very first time:

1. Try opening Moler once, then click "Done" or "Cancel" on the macOS alert.
2. Open System Settings -> Privacy & Security.
3. Scroll down to the Security section and click "Open Anyway" next to Moler.
4. Confirm with your Mac password or Touch ID — macOS remembers your choice
   and will not ask again.

Source code & updates:
https://github.com/sinaghodsi93/moler
EOF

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
