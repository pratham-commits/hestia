#!/bin/sh
# Full Hestia suite: packer, cache, deletion, applications, job catalogs,
# lab-only disk integration, then a headless map/list/select/Trash click-through.
# Live Trash uses unique folders under /tmp. It never touches Downloads,
# Documents, Library, or ~/prods.
set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
"$ROOT/scripts/test-packer.sh"
"$ROOT/scripts/test-cache.sh"
"$ROOT/scripts/test-deletion.sh"
"$ROOT/scripts/test-applications.sh"
"$ROOT/scripts/test-jobs.sh"
"$ROOT/scripts/test-lab.sh"
"$ROOT/scripts/build.sh"
"$ROOT/scripts/test-dmg.sh"
"$ROOT/build/Hestia.app/Contents/MacOS/Hestia" --self-test
