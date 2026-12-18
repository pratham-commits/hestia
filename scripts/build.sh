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
  -o "$BIN" \
  $(cat "$ROOT/build/swift-files.txt")

cp "$ROOT/Hestia/Info.plist" "$APP/Contents/Info.plist"
if [ -f "$ROOT/Hestia/Assets.xcassets/AppIcon.appiconset/AppIcon.icns" ]; then
  cp "$ROOT/Hestia/Assets.xcassets/AppIcon.appiconset/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"
fi
# Ad-hoc sign with the Info.plist bundle id. Linker-signed "Hestia" plus an
# unbound Info.plist makes Full Disk Access forget the app after quit.
codesign --force --sign - --identifier app.hestia.Hestia "$APP"
echo "built $APP"
