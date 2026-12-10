#!/bin/bash
set -e

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_NAME="BluePill"
APP_DIR="$PROJECT_ROOT/$APP_NAME.app"
CONTENTS_DIR="$APP_DIR/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"

ENTITLEMENTS_PATH="$PROJECT_ROOT/Resources/BluePill.entitlements"

if [ -n "${ARCH:-}" ]; then
    ARCH_FLAGS=(--arch "$ARCH")
    ARCH_LABEL="$ARCH"
elif [ "${UNIVERSAL:-0}" = "1" ]; then
    ARCH_FLAGS=(--arch arm64 --arch x86_64)
    ARCH_LABEL="universal (arm64, x86_64)"
else
    HOST_ARCH="$(uname -m)"
    ARCH_FLAGS=(--arch "$HOST_ARCH")
    ARCH_LABEL="$HOST_ARCH"
fi

echo "==> Building $APP_NAME for release ($ARCH_LABEL)..."
cd "$PROJECT_ROOT"
swift build -c release "${ARCH_FLAGS[@]}"

BIN_DIR="$(swift build -c release "${ARCH_FLAGS[@]}" --show-bin-path 2>/dev/null || true)"
RELEASE_BIN="$BIN_DIR/$APP_NAME"
if [ -z "$BIN_DIR" ] || [ ! -f "$RELEASE_BIN" ]; then
    RELEASE_BIN="$PROJECT_ROOT/.build/release/$APP_NAME"
fi

if [ ! -f "$RELEASE_BIN" ]; then
    echo "Error: Binary not found at $RELEASE_BIN"
    exit 1
fi

echo "==> Packaging into $APP_NAME.app..."
rm -rf "$APP_DIR"
mkdir -p "$MACOS_DIR"
mkdir -p "$RESOURCES_DIR"

cp "$RELEASE_BIN" "$MACOS_DIR/$APP_NAME"
chmod +x "$MACOS_DIR/$APP_NAME"
cp "$PROJECT_ROOT/Resources/Info.plist" "$CONTENTS_DIR/Info.plist"
if [ -f "$PROJECT_ROOT/Resources/AppIcon.icns" ]; then
    cp "$PROJECT_ROOT/Resources/AppIcon.icns" "$RESOURCES_DIR/AppIcon.icns"
fi

echo "==> Signing $APP_NAME.app..."
codesign --force --options runtime --entitlements "$ENTITLEMENTS_PATH" --sign "${CODESIGN_IDENTITY:--}" "$APP_DIR"

echo "==> Successfully created $APP_NAME.app at $APP_DIR"
ls -la "$APP_DIR/Contents"
