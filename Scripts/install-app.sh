#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_BUNDLE="$ROOT_DIR/build/Moler.app"
TARGET_APP="/Applications/Moler.app"

if [[ ! -d "$APP_BUNDLE" ]]; then
    "$ROOT_DIR/Scripts/build-app.sh"
fi

echo "==> Stopping any running Moler/MoleApp instance..."
pkill -x Moler 2>/dev/null || true
pkill -x MoleApp 2>/dev/null || true
sleep 0.4

echo "==> Installing Moler.app into /Applications (removing old Mole.app if present)..."
rm -rf /Applications/Mole.app "$TARGET_APP"
cp -R "$APP_BUNDLE" "$TARGET_APP"
xattr -dr com.apple.quarantine "$TARGET_APP" 2>/dev/null || true

echo "==> Registering with macOS LaunchServices & Spotlight cache..."
LSREGISTER="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"
if [[ -x "$LSREGISTER" ]]; then
    "$LSREGISTER" -f "$TARGET_APP" 2>/dev/null || true
fi
mdimport "$TARGET_APP" 2>/dev/null || true

echo "==> Installed: $TARGET_APP"
