#!/bin/sh
# Build Dock icons from the chosen 1024 PNGs. Dark is the default icns.
# Light stays in Resources so the running app can swap when appearance changes.
# Art is clipped to a padded squircle with transparent corners. A square PNG
# or a rounded rect on white shows up as a hard tile / halo in the Dock.
# Swift note: no actool on Command Line Tools, so we cannot compile a .car.
set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SRC="$ROOT/Hestia/Resources/AppIconSources"
DEST="$ROOT/Hestia/Assets.xcassets/AppIcon.appiconset"
MASKED="$ROOT/build/dock-icons"
mkdir -p "$DEST" "$ROOT/build"

if [ ! -f "$SRC/hestia-app-icon-dark.png" ] || [ ! -f "$SRC/hestia-app-icon-light.png" ]; then
  echo "missing AppIconSources PNGs" >&2
  exit 1
fi

python3 "$ROOT/scripts/apply-dock-mask.py" \
  "$SRC/hestia-app-icon-dark.png" \
  "$SRC/hestia-app-icon-light.png" \
  "$MASKED"

DARK="$MASKED/hestia-app-icon-dark.png"
LIGHT="$MASKED/hestia-app-icon-light.png"

resize() {
  sips -z "$1" "$1" "$2" --out "$3" >/dev/null
}

# Dark is the any/default set that iconutil packs into AppIcon.icns.
resize 16 "$DARK" "$DEST/icon_16x16.png"
resize 32 "$DARK" "$DEST/icon_16x16@2x.png"
resize 32 "$DARK" "$DEST/icon_32x32.png"
resize 64 "$DARK" "$DEST/icon_32x32@2x.png"
resize 128 "$DARK" "$DEST/icon_128x128.png"
resize 256 "$DARK" "$DEST/icon_128x128@2x.png"
resize 256 "$DARK" "$DEST/icon_256x256.png"
resize 512 "$DARK" "$DEST/icon_256x256@2x.png"
resize 512 "$DARK" "$DEST/icon_512x512.png"
resize 1024 "$DARK" "$DEST/icon_512x512@2x.png"

# Light variants sit beside them for a future asset catalog compile.
resize 16 "$LIGHT" "$DEST/icon_16x16_light.png"
resize 32 "$LIGHT" "$DEST/icon_16x16@2x_light.png"
resize 32 "$LIGHT" "$DEST/icon_32x32_light.png"
resize 64 "$LIGHT" "$DEST/icon_32x32@2x_light.png"
resize 128 "$LIGHT" "$DEST/icon_128x128_light.png"
resize 256 "$LIGHT" "$DEST/icon_128x128@2x_light.png"
resize 256 "$LIGHT" "$DEST/icon_256x256_light.png"
resize 512 "$LIGHT" "$DEST/icon_256x256@2x_light.png"
resize 512 "$LIGHT" "$DEST/icon_512x512_light.png"
resize 1024 "$LIGHT" "$DEST/icon_512x512@2x_light.png"

cat > "$DEST/Contents.json" <<'JSON'
{
  "images" : [
    { "idiom" : "mac", "size" : "16x16", "scale" : "1x", "filename" : "icon_16x16.png" },
    { "idiom" : "mac", "size" : "16x16", "scale" : "2x", "filename" : "icon_16x16@2x.png" },
    { "idiom" : "mac", "size" : "32x32", "scale" : "1x", "filename" : "icon_32x32.png" },
    { "idiom" : "mac", "size" : "32x32", "scale" : "2x", "filename" : "icon_32x32@2x.png" },
    { "idiom" : "mac", "size" : "128x128", "scale" : "1x", "filename" : "icon_128x128.png" },
    { "idiom" : "mac", "size" : "128x128", "scale" : "2x", "filename" : "icon_128x128@2x.png" },
    { "idiom" : "mac", "size" : "256x256", "scale" : "1x", "filename" : "icon_256x256.png" },
    { "idiom" : "mac", "size" : "256x256", "scale" : "2x", "filename" : "icon_256x256@2x.png" },
    { "idiom" : "mac", "size" : "512x512", "scale" : "1x", "filename" : "icon_512x512.png" },
    { "idiom" : "mac", "size" : "512x512", "scale" : "2x", "filename" : "icon_512x512@2x.png" },
    { "idiom" : "mac", "size" : "16x16", "scale" : "1x", "filename" : "icon_16x16_light.png",
      "appearances" : [{ "appearance" : "luminosity", "value" : "light" }] },
    { "idiom" : "mac", "size" : "16x16", "scale" : "2x", "filename" : "icon_16x16@2x_light.png",
      "appearances" : [{ "appearance" : "luminosity", "value" : "light" }] },
    { "idiom" : "mac", "size" : "32x32", "scale" : "1x", "filename" : "icon_32x32_light.png",
      "appearances" : [{ "appearance" : "luminosity", "value" : "light" }] },
    { "idiom" : "mac", "size" : "32x32", "scale" : "2x", "filename" : "icon_32x32@2x_light.png",
      "appearances" : [{ "appearance" : "luminosity", "value" : "light" }] },
    { "idiom" : "mac", "size" : "128x128", "scale" : "1x", "filename" : "icon_128x128_light.png",
      "appearances" : [{ "appearance" : "luminosity", "value" : "light" }] },
    { "idiom" : "mac", "size" : "128x128", "scale" : "2x", "filename" : "icon_128x128@2x_light.png",
      "appearances" : [{ "appearance" : "luminosity", "value" : "light" }] },
    { "idiom" : "mac", "size" : "256x256", "scale" : "1x", "filename" : "icon_256x256_light.png",
      "appearances" : [{ "appearance" : "luminosity", "value" : "light" }] },
    { "idiom" : "mac", "size" : "256x256", "scale" : "2x", "filename" : "icon_256x256@2x_light.png",
      "appearances" : [{ "appearance" : "luminosity", "value" : "light" }] },
    { "idiom" : "mac", "size" : "512x512", "scale" : "1x", "filename" : "icon_512x512_light.png",
      "appearances" : [{ "appearance" : "luminosity", "value" : "light" }] },
    { "idiom" : "mac", "size" : "512x512", "scale" : "2x", "filename" : "icon_512x512@2x_light.png",
      "appearances" : [{ "appearance" : "luminosity", "value" : "light" }] }
  ],
  "info" : { "author" : "xcode", "version" : 1 }
}
JSON

ICONSET="$ROOT/build/AppIcon.iconset"
rm -rf "$ICONSET"
mkdir -p "$ICONSET"
for f in \
  icon_16x16.png icon_16x16@2x.png \
  icon_32x32.png icon_32x32@2x.png \
  icon_128x128.png icon_128x128@2x.png \
  icon_256x256.png icon_256x256@2x.png \
  icon_512x512.png icon_512x512@2x.png
do
  cp "$DEST/$f" "$ICONSET/$f"
done
iconutil -c icns -o "$DEST/AppIcon.icns" "$ICONSET"
rm -rf "$ICONSET"
echo "wrote $DEST/AppIcon.icns"
