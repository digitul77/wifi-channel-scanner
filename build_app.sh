#!/usr/bin/env bash
set -euo pipefail

APP_NAME="Wi-Fi Channel Scanner"
EXEC_NAME="WiFiChannelScanner"
ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
DIST_DIR="$ROOT_DIR/dist"
BUILD_DIR="$ROOT_DIR/.build/release-bin"
APP_BUNDLE="$DIST_DIR/$APP_NAME.app"
MOD_CACHE="${CLANG_MODULE_CACHE_PATH:-/tmp/wifi-scanner-modcache}"
UNIVERSAL=false

if [[ "${1:-}" == "--universal" ]]; then
    UNIVERSAL=true
fi

# Select an SDK compatible with the active toolchain.
# CommandLineTools without Xcode.app lacks SwiftUIMacros needed by MacOSX27.3.sdk,
# so fall back to MacOSX26.5.sdk when present and Xcode is not selected.
select_sdk() {
    if [[ -n "${SDKROOT:-}" && -d "$SDKROOT" ]]; then
        echo "$SDKROOT"
        return
    fi

    local dev_dir
    dev_dir="$(xcode-select -p 2>/dev/null || true)"
    if [[ "$dev_dir" == "/Library/Developer/CommandLineTools" ]]; then
        if [[ -d "/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk" ]]; then
            echo "/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk"
            return
        fi
    fi
    xcrun --show-sdk-path
}

SDK_PATH="$(select_sdk)"
SOURCES=("$ROOT_DIR"/Sources/WiFiChannelScanner/*.swift)
COMMON_FLAGS=(
    -O
    -parse-as-library
    -sdk "$SDK_PATH"
    -module-cache-path "$MOD_CACHE"
    -framework CoreWLAN
    -framework CoreLocation
    -framework AppKit
    -framework SwiftUI
)

mkdir -p "$BUILD_DIR" "$MOD_CACHE"

echo "==> Using SDK: $SDK_PATH"

if [[ "$UNIVERSAL" == "true" ]]; then
    echo "==> Compiling arm64..."
    swiftc "${COMMON_FLAGS[@]}" -target arm64-apple-macosx14.0 \
        -o "$BUILD_DIR/${EXEC_NAME}-arm64" "${SOURCES[@]}"

    echo "==> Compiling x86_64..."
    swiftc "${COMMON_FLAGS[@]}" -target x86_64-apple-macosx14.0 \
        -o "$BUILD_DIR/${EXEC_NAME}-x86_64" "${SOURCES[@]}"

    echo "==> Creating universal binary..."
    lipo -create \
        "$BUILD_DIR/${EXEC_NAME}-arm64" \
        "$BUILD_DIR/${EXEC_NAME}-x86_64" \
        -output "$BUILD_DIR/$EXEC_NAME"
else
    ARCH="$(uname -m)"
    echo "==> Compiling $ARCH..."
    swiftc "${COMMON_FLAGS[@]}" -target "${ARCH}-apple-macosx14.0" \
        -o "$BUILD_DIR/$EXEC_NAME" "${SOURCES[@]}"
fi

echo "==> Packaging $APP_BUNDLE..."
rm -rf "$APP_BUNDLE"
mkdir -p "$APP_BUNDLE/Contents/MacOS" "$APP_BUNDLE/Contents/Resources"

cp "$BUILD_DIR/$EXEC_NAME" "$APP_BUNDLE/Contents/MacOS/$EXEC_NAME"
chmod +x "$APP_BUNDLE/Contents/MacOS/$EXEC_NAME"
cp "$ROOT_DIR/Resources/Info.plist" "$APP_BUNDLE/Contents/Info.plist"
cp "$ROOT_DIR/Resources/PkgInfo" "$APP_BUNDLE/Contents/PkgInfo"
cp "$ROOT_DIR/Resources/AppIcon.icns" "$APP_BUNDLE/Contents/Resources/AppIcon.icns"

echo "==> Signing app bundle (ad-hoc)..."
codesign --force --deep --sign - "$APP_BUNDLE"

echo "==> Done! App bundle created at:"
echo "    $APP_BUNDLE"
