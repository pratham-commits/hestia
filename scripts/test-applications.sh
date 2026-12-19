#!/bin/sh
# Applications catalog and bundle-size tests.
set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SDK="$(xcrun --show-sdk-path --sdk macosx)"
OUT="$ROOT/build/application-tests"
mkdir -p "$ROOT/build"
swiftc -parse-as-library \
  -target arm64-apple-macosx14.0 \
  -sdk "$SDK" \
  -o "$OUT" \
  "$ROOT/Hestia/Shared/FileNode.swift" \
  "$ROOT/Hestia/Shared/QueryMatch.swift" \
  "$ROOT/Hestia/Scanner/FileIdentity.swift" \
  "$ROOT/Hestia/Scanner/DirectoryWalk.swift" \
  "$ROOT/Hestia/Jobs/ApplicationCatalog.swift" \
  "$ROOT/HestiaTests/ApplicationTests.swift"
"$OUT"
echo "ok  application catalog tests"
