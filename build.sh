#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$ROOT_DIR"

APP_NAME="Memora"
BUILD_DIR="$ROOT_DIR/build"
APP_BUNDLE="$BUILD_DIR/$APP_NAME.app"
CONTENTS_DIR="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"

SDK_PATH="$(xcrun --show-sdk-path)"
SWIFT_FILES=()
while IFS= read -r file; do
    SWIFT_FILES+=("$file")
done < <(find "$ROOT_DIR/Sources/Memora" -name '*.swift' | sort)

mkdir -p "$MACOS_DIR" "$RESOURCES_DIR" "$BUILD_DIR/arm64" "$BUILD_DIR/x86_64" "$BUILD_DIR/ModuleCache"

COMMON_FLAGS=(
    -O
    -parse-as-library
    -module-cache-path "$BUILD_DIR/ModuleCache"
    -sdk "$SDK_PATH"
    -framework AppKit
    -framework SwiftUI
    -framework Carbon
    -framework CoreGraphics
    -framework CoreImage
    -framework CryptoKit
    -framework UniformTypeIdentifiers
)

echo "==> Cleaning previous build..."
rm -rf "$APP_BUNDLE"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR" "$BUILD_DIR/arm64" "$BUILD_DIR/x86_64" "$BUILD_DIR/ModuleCache"

ARM64_BIN="$BUILD_DIR/arm64/$APP_NAME"
X86_BIN="$BUILD_DIR/x86_64/$APP_NAME"
UNIVERSAL_BIN="$MACOS_DIR/$APP_NAME"

echo "==> Building Apple Silicon (arm64) release binary..."
swiftc -target arm64-apple-macosx13.0 "${COMMON_FLAGS[@]}" "${SWIFT_FILES[@]}" -o "$ARM64_BIN"

echo "==> Building Intel (x86_64) release binary..."
swiftc -target x86_64-apple-macosx13.0 "${COMMON_FLAGS[@]}" "${SWIFT_FILES[@]}" -o "$X86_BIN"

echo "==> Creating Universal Binary with lipo..."
lipo -create "$ARM64_BIN" "$X86_BIN" -output "$UNIVERSAL_BIN"
chmod +x "$UNIVERSAL_BIN"

echo "==> Generating AppIcon.icns..."
swift -module-cache-path "$BUILD_DIR/ModuleCache" "$ROOT_DIR/scripts/generate_icon.swift" "$RESOURCES_DIR/AppIcon.icns"

echo "==> Copying Info.plist..."
cp "$ROOT_DIR/Resources/Info.plist" "$CONTENTS_DIR/Info.plist"

echo "==> Signing app bundle (ad-hoc)..."
codesign --force --deep --sign - "$APP_BUNDLE"

echo "==> Verifying Universal Binary architectures..."
lipo -info "$UNIVERSAL_BIN"

echo "==> Build complete: $APP_BUNDLE"
