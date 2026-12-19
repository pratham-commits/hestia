#!/bin/sh
# Pack Hestia.app into an unsigned UDZO disk image.
# Gatekeeper will warn until Apple notarizes a paid Developer ID.
set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP="$ROOT/build/Hestia.app"
if [ ! -d "$APP" ]; then
  "$ROOT/scripts/build.sh"
fi
VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$APP/Contents/Info.plist")"
STAGING="$ROOT/build/dmg-staging"
DMG="$ROOT/build/Hestia-$VERSION.dmg"
rm -rf "$STAGING"
mkdir -p "$STAGING"
ditto "$APP" "$STAGING/Hestia.app"
ln -s /Applications "$STAGING/Applications"
rm -f "$DMG"
hdiutil create \
  -volname "Hestia $VERSION" \
  -srcfolder "$STAGING" \
  -ov \
  -format UDZO \
  -imagekey zlib-level=9 \
  "$DMG" >/dev/null
echo "wrote $DMG"
