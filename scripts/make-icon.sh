#!/bin/sh
# Rasterize the hearth mark into AppIcon.icns. No Xcode needed.
set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SDK="$(xcrun --show-sdk-path --sdk macosx)"
OUT="$ROOT/build/make-icon"
DEST="$ROOT/Hestia/Assets.xcassets/AppIcon.appiconset"
mkdir -p "$ROOT/build" "$DEST"
swiftc -parse-as-library \
  -target arm64-apple-macosx14.0 \
  -sdk "$SDK" \
  -framework AppKit \
  -framework SwiftUI \
  -o "$OUT" \
  "$ROOT/Hestia/App/HearthTheme.swift" \
  "$ROOT/Hestia/Shared/ShrineIcons.swift" \
  "$ROOT/scripts/make-icon.swift"
"$OUT" "$DEST"
