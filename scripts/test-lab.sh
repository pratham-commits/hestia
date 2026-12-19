#!/bin/sh
# On-disk leftover, junk, plugin, and Trash checks against throwaway labs.
set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SDK="$(xcrun --show-sdk-path --sdk macosx)"
OUT="$ROOT/build/lab-integration-tests"
mkdir -p "$ROOT/build"
swiftc -parse-as-library \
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
  "$ROOT/Hestia/Scanner/FileIdentity.swift" \
  "$ROOT/Hestia/Scanner/DirectoryWalk.swift" \
  "$ROOT/HestiaTests/LabFixture.swift" \
  "$ROOT/HestiaTests/LabIntegrationTests.swift"
"$OUT"
echo "ok  lab integration tests"
