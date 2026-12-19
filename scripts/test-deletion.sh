#!/bin/sh
# Denylist and Trash-service tests. Also checks that only Deletion/ moves files.
set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SDK="$(xcrun --show-sdk-path --sdk macosx)"
OUT="$ROOT/build/deletion-tests"
mkdir -p "$ROOT/build"
swiftc -parse-as-library \
  -target arm64-apple-macosx14.0 \
  -sdk "$SDK" \
  -o "$OUT" \
  "$ROOT/Hestia/Deletion/ProtectedPaths.swift" \
  "$ROOT/Hestia/Deletion/DeletionService.swift" \
  "$ROOT/Hestia/Jobs/DockerPruneCatalog.swift" \
  "$ROOT/HestiaTests/DeletionTests.swift"
"$OUT"

# Production code: only DeletionService may call these FileManager APIs.
if grep -R -nE "\.trashItem\(|removeItem\(" "$ROOT/Hestia" --include='*.swift' \
  | grep -v "Hestia/Deletion/DeletionService.swift"; then
  echo "FAIL  FileManager removal leaked outside Deletion/" >&2
  exit 1
fi
echo "ok  only DeletionService calls trashItem"
