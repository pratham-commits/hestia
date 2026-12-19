#!/bin/sh
# Packer unit tests, then the app's headless map/list click-through.
set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
"$ROOT/scripts/test-packer.sh"
"$ROOT/scripts/test-cache.sh"
"$ROOT/scripts/test-deletion.sh"
"$ROOT/scripts/test-applications.sh"
"$ROOT/scripts/test-jobs.sh"
"$ROOT/scripts/test-lab.sh"
"$ROOT/scripts/build.sh"
"$ROOT/build/Hestia.app/Contents/MacOS/Hestia" --self-test
