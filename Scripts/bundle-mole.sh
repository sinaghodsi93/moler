#!/usr/bin/env bash
set -euo pipefail

# Bundles a self-contained, Universal (arm64 + x86_64) Mole engine into:
#   <target_dir> (e.g. build/Moler.app/Contents/Resources/mole)
#
# Uses local Mole scripts (from Homebrew Cellar or downloaded release tarball)
# plus official tw93/mole prebuilt Go binaries for both arm64 and amd64,
# verified via SHA256SUMS and combined into Universal Mach-O binaries with lipo.

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TARGET_DIR="${1:?Usage: bundle-mole.sh <target_mole_dir>}"
MOLE_VERSION="${MOLE_VERSION:-1.76.0}"
MOLE_TAG="V${MOLE_VERSION}"
CACHE_DIR="$ROOT_DIR/build/mole-cache/${MOLE_VERSION}"

mkdir -p "$CACHE_DIR"

download_asset() {
    local name="$1"
    local dest="$CACHE_DIR/$name"
    if [[ -f "$dest" ]]; then
        return 0
    fi
    local url="https://github.com/tw93/mole/releases/download/${MOLE_TAG}/${name}"
    echo "    Downloading ${name} from tw93/mole ${MOLE_TAG}..."
    curl -fsSL --retry 3 --connect-timeout 15 --max-time 120 "$url" -o "$dest.tmp"
    mv "$dest.tmp" "$dest"
}

echo "==> Preparing Universal Mole v${MOLE_VERSION} engine..."

# 1. Fetch official checksums + arm64 & amd64 Go binaries
download_asset "SHA256SUMS"
download_asset "status-darwin-arm64"
download_asset "status-darwin-amd64"
download_asset "analyze-darwin-arm64"
download_asset "analyze-darwin-amd64"

echo "    Verifying SHA-256 checksums against official SHA256SUMS..."
for asset in status-darwin-arm64 status-darwin-amd64 analyze-darwin-arm64 analyze-darwin-amd64; do
    expected="$(awk -v f="$asset" '$2 == f || $2 == "*"f { print $1; exit }' "$CACHE_DIR/SHA256SUMS")"
    if [[ -z "$expected" ]]; then
        echo "Error: Could not find checksum for $asset in SHA256SUMS" >&2
        exit 1
    fi
    actual="$(shasum -a 256 "$CACHE_DIR/$asset" | awk '{print $1}')"
    if [[ "$actual" != "$expected" ]]; then
        echo "Error: Checksum mismatch for $asset (expected $expected, got $actual)" >&2
        rm -f "$CACHE_DIR/$asset"
        exit 1
    fi
done
echo "    All 4 binary SHA-256 checksums verified."

# 2. Locate Mole script tree (prefer local Homebrew Cellar matching MOLE_VERSION, else download tarball)
MOLE_SCRIPTS_SRC=""
for candidate in \
    "/opt/homebrew/Cellar/mole/${MOLE_VERSION}/libexec" \
    "/usr/local/Cellar/mole/${MOLE_VERSION}/libexec" \
    "/opt/homebrew/opt/mole/libexec" \
    "/usr/local/opt/mole/libexec"; do
    if [[ -f "$candidate/mole" && -d "$candidate/lib" && -d "$candidate/bin" ]]; then
        MOLE_SCRIPTS_SRC="$candidate"
        break
    fi
done

if [[ -z "$MOLE_SCRIPTS_SRC" ]]; then
    TARBALL="$CACHE_DIR/mole-${MOLE_TAG}.tar.gz"
    SRC_EXTRACT="$CACHE_DIR/src"
    if [[ ! -d "$SRC_EXTRACT/lib" ]]; then
        echo "    Downloading Mole ${MOLE_TAG} source archive..."
        curl -fsSL --retry 3 "https://github.com/tw93/mole/archive/refs/tags/${MOLE_TAG}.tar.gz" -o "$TARBALL.tmp"
        mv "$TARBALL.tmp" "$TARBALL"
        rm -rf "$SRC_EXTRACT"
        mkdir -p "$SRC_EXTRACT"
        tar -xzf "$TARBALL" -C "$SRC_EXTRACT" --strip-components=1
    fi
    MOLE_SCRIPTS_SRC="$SRC_EXTRACT"
fi

echo "    Copying Mole scripts from: $MOLE_SCRIPTS_SRC"
rm -rf "$TARGET_DIR"
mkdir -p "$TARGET_DIR/bin" "$TARGET_DIR/lib"

cp "$MOLE_SCRIPTS_SRC/mole" "$TARGET_DIR/mole"
cp -R "$MOLE_SCRIPTS_SRC/lib/." "$TARGET_DIR/lib/"
for f in "$MOLE_SCRIPTS_SRC/bin/"*.sh; do
    [[ -f "$f" ]] && cp "$f" "$TARGET_DIR/bin/"
done

# 3. Create Universal (arm64 + x86_64) Go helper binaries via lipo
echo "    Fusing Universal (arm64 + x86_64) status-go and analyze-go..."
lipo -create \
    "$CACHE_DIR/status-darwin-arm64" \
    "$CACHE_DIR/status-darwin-amd64" \
    -output "$TARGET_DIR/bin/status-go"

lipo -create \
    "$CACHE_DIR/analyze-darwin-arm64" \
    "$CACHE_DIR/analyze-darwin-amd64" \
    -output "$TARGET_DIR/bin/analyze-go"

chmod +x "$TARGET_DIR/mole" "$TARGET_DIR/bin/"*.sh "$TARGET_DIR/bin/status-go" "$TARGET_DIR/bin/analyze-go"

# Ensure no extended quarantine attributes creep into bundled resources
xattr -cr "$TARGET_DIR" 2>/dev/null || true

echo "    Bundled Universal engine binary architectures:"
lipo -info "$TARGET_DIR/bin/status-go"
lipo -info "$TARGET_DIR/bin/analyze-go"
