#!/bin/sh
# Compile the size-cache actor with a tiny test binary. No Xcode needed.
set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SDK="$(xcrun --show-sdk-path --sdk macosx)"
OUT="$ROOT/build/cache-tests"
mkdir -p "$ROOT/build"
swiftc -parse-as-library \
  -target arm64-apple-macosx14.0 \
  -sdk "$SDK" \
  -lsqlite3 \
  -o "$OUT" \
  "$ROOT/Hestia/Scanner/FileIdentity.swift" \
  "$ROOT/Hestia/Scanner/SizeCache.swift" \
  "$ROOT/HestiaTests/CacheTests.swift"
"$OUT"
