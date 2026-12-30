#!/bin/zsh
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="VersionRadar"
APP_BUNDLE="$ROOT_DIR/$APP_NAME.app"
BUILD_CONFIG="${1:-release}"

SDK_PATH="/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk"
if [[ ! -d "$SDK_PATH" ]]; then
    SDK_PATH="$(xcrun --show-sdk-path)"
fi

SWIFT_FLAGS=(-swift-version 5 -target arm64-apple-macosx14.0 -sdk "$SDK_PATH" -parse-as-library)
if [[ "$BUILD_CONFIG" == "release" ]]; then
    SWIFT_FLAGS+=(-O)
else
    SWIFT_FLAGS+=(-Onone -g)
fi

mkdir -p "$ROOT_DIR/.build/direct"
BIN_PATH="$ROOT_DIR/.build/direct/$APP_NAME"

echo "Building $APP_NAME ($BUILD_CONFIG) with SDK $(basename "$SDK_PATH")..."
cd "$ROOT_DIR"

SOURCES=("${(@f)$(find Sources/VersionRadar -name '*.swift' | sort)}")
swiftc "${SWIFT_FLAGS[@]}" \
    -framework SwiftUI \
    -framework AppKit \
    -framework UserNotifications \
    -framework ServiceManagement \
    "${SOURCES[@]}" \
    -o "$BIN_PATH"

echo "Packaging $APP_BUNDLE..."
rm -rf "$APP_BUNDLE"
mkdir -p "$APP_BUNDLE/Contents/MacOS"
mkdir -p "$APP_BUNDLE/Contents/Resources"

cp "$BIN_PATH" "$APP_BUNDLE/Contents/MacOS/$APP_NAME"
cp "$ROOT_DIR/Resources/Info.plist" "$APP_BUNDLE/Contents/Info.plist"
chmod +x "$APP_BUNDLE/Contents/MacOS/$APP_NAME"

codesign --force --deep --sign - "$APP_BUNDLE" >/dev/null 2>&1 || true

echo "Done! App bundle ready at: $APP_BUNDLE"
