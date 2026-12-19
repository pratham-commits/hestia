#!/bin/sh
# Build Hestia.app with the Command Line Tools. No third-party build system.
set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SDK="$(xcrun --show-sdk-path --sdk macosx)"
APP="$ROOT/build/Hestia.app"
BIN="$APP/Contents/MacOS/Hestia"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
find "$ROOT/Hestia" -name '*.swift' | sort > "$ROOT/build/swift-files.txt"

# shellcheck disable=SC2046
swiftc -parse-as-library \
  -target arm64-apple-macosx14.0 \
  -sdk "$SDK" \
  -O \
  -framework SwiftUI \
  -framework AppKit \
  -framework UniformTypeIdentifiers \
  -lsqlite3 \
  -o "$BIN" \
  $(cat "$ROOT/build/swift-files.txt")

cp "$ROOT/Hestia/Info.plist" "$APP/Contents/Info.plist"
# Dark default icns plus both 1024 PNGs so the running app can switch appearance.
"$ROOT/scripts/make-icon.sh"
cp "$ROOT/Hestia/Assets.xcassets/AppIcon.appiconset/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"
cp "$ROOT/build/dock-icons/hestia-app-icon-dark.png" "$APP/Contents/Resources/hestia-app-icon-dark.png"
cp "$ROOT/build/dock-icons/hestia-app-icon-light.png" "$APP/Contents/Resources/hestia-app-icon-light.png"
cp "$ROOT/build/dock-icons/hestia-mark.png" "$APP/Contents/Resources/hestia-mark.png"
# Sign with a stable local identity so Full Disk Access survives rebuilds.
# Ad-hoc signatures bind FDA to a CDHash that changes every build.
IDENTITY="$("$ROOT/scripts/ensure-signing-identity.sh")"
KEYCHAIN="${HOME}/Library/Application Support/Hestia/codesign.keychain-db"
codesign --force --sign "$IDENTITY" --keychain "$KEYCHAIN" --identifier app.hestia.Hestia "$APP"
# Nudge Launch Services so Finder and the Dock pick up the new icns.
touch "$APP"
echo "built $APP"
