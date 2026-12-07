#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT_DIR"

APP_BUNDLE="$ROOT_DIR/build/Memora.app"
if [ ! -d "$APP_BUNDLE" ]; then
    echo "build/Memora.app not found. Running build.sh first..."
    "$ROOT_DIR/build.sh"
fi

RELEASE_DIR="$ROOT_DIR"
STAGING_DIR="$ROOT_DIR/build/dmg-staging"
DMG_NAME="Memora-1.0.0-universal.dmg"
DMG_PATH="$RELEASE_DIR/$DMG_NAME"

rm -rf "$STAGING_DIR"
mkdir -p "$STAGING_DIR" "$RELEASE_DIR"

cp -R "$APP_BUNDLE" "$STAGING_DIR/Memora.app"
ln -s /Applications "$STAGING_DIR/Applications"

rm -f "$DMG_PATH"
hdiutil create \
    -volname "Memora" \
    -srcfolder "$STAGING_DIR" \
    -ov \
    -format UDZO \
    "$DMG_PATH"

rm -rf "$STAGING_DIR"

(cd "$RELEASE_DIR" && shasum -a 256 "$DMG_NAME" > SHA256SUMS.txt)

echo "==> DMG created: $DMG_PATH"
ls -lh "$DMG_PATH"
cat "$RELEASE_DIR/SHA256SUMS.txt"
