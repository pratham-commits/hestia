# Hestia

Native macOS app that shows what takes up disk space.

**0.0.2** maps the disk and can Move to Trash with a preview. Sidebar jobs cover Applications, leftovers, large files, developer junk, Homebrew, and plugins. Homebrew and Docker show the command and warn that it is not Trash.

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

Packer, cache, deletion, job catalogs, lab-only disk checks, then a headless click-through of map, list, select, and Trash. Live Trash uses throwaway temp folders. PNG dumps land in `/tmp/hestia-self-test/`.

`docs/` and `.cursorrules` are gitignored planning notes. They are not part of the app.
