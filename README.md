# Hestia

Native macOS app that shows what takes up disk space.

**0.0.1** is a read-only storage map and Finder-style list. It does not move files to Trash yet, match leftovers, or talk to Homebrew.

Swift 6, SwiftUI + AppKit, macOS 14+, Apple Silicon. No third-party libraries, no Electron, no web views.

## Open in Xcode

This Mac may only have Command Line Tools. If you have Xcode.app:

```
open Hestia.xcodeproj
```

The target is **Hestia**, arm64, macOS 14. Run from the scheme. Full Disk Access is a System Settings permission, not an Xcode capability.

## Build without Xcode

```
./scripts/build.sh
open build/Hestia.app
```

That compiles every `Hestia/**/*.swift` file with `swiftc` and copies `Info.plist` plus the hearth icon.

## Tests

```
./scripts/self-test.sh
```

Packer unit tests, then a headless click-through of map nest / enter / minus / back / list expand. PNG dumps land in `/tmp/hestia-self-test/`.

`docs/` and `.cursorrules` are gitignored planning notes. They are not part of the app.
