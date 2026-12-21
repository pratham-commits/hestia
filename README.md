# Hestia

A native macOS app that maps disk use and can Move to Trash with a preview. Apple Silicon, macOS 14 or later. Swift 6, SwiftUI and AppKit. No third-party libraries, no sandbox, no network calls.

**0.0.4.** Unsigned. Gatekeeper will warn until a paid Apple Developer ID signs and notarizes a build.

## What it does

One window, seven jobs:

- **Storage map** — treemap and list of the disk. Tiles can show which installed app owns a folder.
- **Applications** — `/Applications`, `~/Applications`, and `/System/Applications`. Removing an app also previews leftovers matched by exact bundle ID or a known path.
- **Leftovers** — files of gone apps, matched by exact reverse-DNS bundle ID or a known path (including installer packages and receipts). Not a display-name guess.
- **Large files** — 100 MB or larger, outside Library and a few other skipped folders.
- **Developer junk** — named cache folders. Docker prune is a command, not Trash.
- **Homebrew** — formulae and casks. Uninstall is `brew`, with a second confirm. Zap needs an extra checkbox.
- **Plugins and services** — LaunchAgents, login items, system extensions. Trash only.

Files leave disk only through Trash. Homebrew and Docker print the command and say it is not Trash. Full Disk Access is optional; without it, Mail and other protected folders stay unread.

## Run a build

Download the `.dmg` from [Releases](https://github.com/pratham-commits/hestia/releases) when one is attached, drag **Hestia** onto **Applications**, then open it. macOS will warn that the developer cannot be verified. That is expected for this unsigned build.

Or build from source:

```
./scripts/build.sh
open build/Hestia.app
```

`./scripts/pack-dmg.sh` writes `build/Hestia-<version>.dmg` (unsigned UDZO, with an Applications symlink).

## Tests

```
./scripts/self-test.sh
```

Packer, cache, deletion, job catalogs, lab-only disk checks, disk image contents, then a headless click-through of map, list, select, and Trash. Live Trash uses throwaway temp folders, not Downloads or Documents.

## License

[PolyForm Noncommercial License 1.0.0](https://polyformproject.org/licenses/noncommercial/1.0.0). See [LICENSE](LICENSE).

You may use, copy, and change Hestia for personal and other noncommercial purposes, and you must keep the copyright notice. These terms do not grant the right to sell Hestia or to use or redistribute it commercially. Pratham Shah holds the copyright and can sell it.
