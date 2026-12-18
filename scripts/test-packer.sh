#!/bin/sh
# Compile TreemapPacker with a tiny test binary. No Xcode needed.
set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SDK="$(xcrun --show-sdk-path --sdk macosx)"
OUT="$ROOT/build/packer-tests"
mkdir -p "$ROOT/build"
swiftc -parse-as-library \
  -target arm64-apple-macosx14.0 \
  -sdk "$SDK" \
  -o "$OUT" \
  "$ROOT/Hestia/Map/TreemapPacker.swift" \
  "$ROOT/HestiaTests/PackerTests.swift"
"$OUT"
