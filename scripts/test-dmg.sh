#!/bin/sh
# Mount the packed DMG and check Hestia.app plus the Applications shortcut.
# Does not copy into /Applications and does not run the packed app.
set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
"$ROOT/scripts/pack-dmg.sh"
APP="$ROOT/build/Hestia.app"
VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$APP/Contents/Info.plist")"
DMG="$ROOT/build/Hestia-$VERSION.dmg"
test -f "$DMG"
hdiutil imageinfo -format "$DMG" | grep -q UDZO
MOUNT="$(mktemp -d "$ROOT/build/hestia-dmg-XXXX")"
# Attach without Finder so the test can run headless.
hdiutil attach -nobrowse -readonly -mountpoint "$MOUNT" "$DMG" >/dev/null
cleanup() {
  hdiutil detach "$MOUNT" -quiet >/dev/null 2>&1 || true
  rmdir "$MOUNT" 2>/dev/null || true
}
trap cleanup EXIT
test -d "$MOUNT/Hestia.app"
test -x "$MOUNT/Hestia.app/Contents/MacOS/Hestia"
test -L "$MOUNT/Applications"
# The shortcut must point at /Applications, not a copy of that folder.
TARGET="$(readlink "$MOUNT/Applications")"
test "$TARGET" = "/Applications"
echo "ok  dmg contains Hestia.app and Applications"
