#!/bin/sh
# Time leftover-gap hot paths. Lab and fake apps only.
set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SDK="$(xcrun --show-sdk-path --sdk macosx)"
OUT="$ROOT/build/lag-profile"
mkdir -p "$ROOT/build"
swiftc -parse-as-library \
  -O \
  -target arm64-apple-macosx14.0 \
  -sdk "$SDK" \
  -o "$OUT" \
  "$ROOT/Hestia/Shared/FileNode.swift" \
  "$ROOT/Hestia/Shared/QueryMatch.swift" \
  "$ROOT/Hestia/Deletion/ProtectedPaths.swift" \
  "$ROOT/Hestia/Deletion/DeletionService.swift" \
  "$ROOT/Hestia/Jobs/ApplicationCatalog.swift" \
  "$ROOT/Hestia/Jobs/LeftoverCatalog.swift" \
  "$ROOT/Hestia/Jobs/LargeFileCatalog.swift" \
  "$ROOT/Hestia/Jobs/DeveloperJunkCatalog.swift" \
  "$ROOT/Hestia/Jobs/HomebrewCatalog.swift" \
  "$ROOT/Hestia/Jobs/PluginCatalog.swift" \
  "$ROOT/Hestia/Jobs/OwnershipIndex.swift" \
  "$ROOT/Hestia/Scanner/FileIdentity.swift" \
  "$ROOT/Hestia/Scanner/DirectoryWalk.swift" \
  "$ROOT/HestiaTests/LagProfile.swift"
"$OUT"
echo "ok  lag profile"
