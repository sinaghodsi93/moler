#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BUILD_DIR="$ROOT_DIR/build"
APP_BUNDLE="$BUILD_DIR/Moler.app"
CONTENTS_DIR="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"

cd "$ROOT_DIR"

mkdir -p "$BUILD_DIR"

echo "==> Building Apple Silicon (arm64) release slice..."
swift build -c release --triple arm64-apple-macosx
ARM64_SRC="$(swift build -c release --triple arm64-apple-macosx --show-bin-path)/Moler"
ARM64_BIN="$BUILD_DIR/Moler-arm64"
cp "$ARM64_SRC" "$ARM64_BIN"

echo "==> Building Intel (x86_64) release slice..."
swift build -c release --triple x86_64-apple-macosx
X86_SRC="$(swift build -c release --triple x86_64-apple-macosx --show-bin-path)/Moler"
X86_BIN="$BUILD_DIR/Moler-x86_64"
cp "$X86_SRC" "$X86_BIN"

if [[ ! -x "$ARM64_BIN" || ! -x "$X86_BIN" ]]; then
    echo "Error: One or both architecture slices failed to build." >&2
    exit 1
fi

echo "==> Assembling Universal Moler.app bundle..."
rm -rf "$APP_BUNDLE"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"

lipo -create "$ARM64_BIN" "$X86_BIN" -output "$MACOS_DIR/Moler"
rm -f "$ARM64_BIN" "$X86_BIN"
chmod +x "$MACOS_DIR/Moler"
echo "==> Universal binary architectures:"
lipo -info "$MACOS_DIR/Moler"

echo "==> Generating 3D macOS AppIcon.icns..."
ICON_SRC="$ROOT_DIR/Assets/MolerIcon3D-raw.jpg"
ICONSET_DIR="$BUILD_DIR/AppIcon.iconset"
rm -rf "$ICONSET_DIR"
swift "$ROOT_DIR/Scripts/generate-icon.swift" "$ICON_SRC" "$ICONSET_DIR" "$ROOT_DIR/Assets/MolerIcon3D.png"
iconutil -c icns "$ICONSET_DIR" -o "$RESOURCES_DIR/AppIcon.icns"
cp "$ROOT_DIR/Assets/MolerIcon3D.png" "$RESOURCES_DIR/MolerIcon3D.png"
cp "$ROOT_DIR/Assets/MolerIcon3D-raw.jpg" "$RESOURCES_DIR/MolerSweep3D.jpg"
cp "$ROOT_DIR/Assets/MolerPeek3D.jpg" "$RESOURCES_DIR/MolerPeek3D.jpg"
cp "$ROOT_DIR/Assets/MolerCleanup3D.jpg" "$RESOURCES_DIR/MolerCleanup3D.jpg"
cp "$ROOT_DIR/Assets/MolerSpaceLens3D.jpg" "$RESOURCES_DIR/MolerSpaceLens3D.jpg"
cp "$ROOT_DIR/Assets/MolerRAM3D.jpg" "$RESOURCES_DIR/MolerRAM3D.jpg"
cp "$ROOT_DIR/Assets/"{Workshop,Observatory,SortingRoom}.jpg "$RESOURCES_DIR/"
rm -rf "$ICONSET_DIR"

echo "==> Bundling self-contained Universal Mole engine..."
"$ROOT_DIR/Scripts/bundle-mole.sh" "$RESOURCES_DIR/mole"

bash "$ROOT_DIR/Scripts/build-basic-clean.sh" "$RESOURCES_DIR/mole"

cat > "$CONTENTS_DIR/Info.plist" << 'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleDisplayName</key>
    <string>Moler</string>
    <key>CFBundleExecutable</key>
    <string>Moler</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>dev.moler.macgui</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>Moler</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0.10</string>
    <key>CFBundleVersion</key>
    <string>11</string>
    <key>LSApplicationCategoryType</key>
    <string>public.app-category.utilities</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
    <key>NSSupportsAutomaticTermination</key>
    <false/>
</dict>
</plist>
EOF

echo "==> Signing Universal app bundle & bundled helpers (ad-hoc)..."
codesign --force --sign - "$RESOURCES_DIR/mole/bin/status-go"
codesign --force --sign - "$RESOURCES_DIR/mole/bin/analyze-go"
codesign --force --deep --sign - "$APP_BUNDLE"
codesign --verify --deep --strict "$APP_BUNDLE"

echo "==> Done! Built Universal app: $APP_BUNDLE"
