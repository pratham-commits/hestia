// Dock icon: dark orange-outline by default, plaster in light appearance.
// PNGs are already a padded squircle with transparent corners — setting
// `applicationIconImage` does not apply Dock's mask, so a square would show.
// Swift note: Command Line Tools cannot compile an Assets.car, so both
// 1024 PNGs live in Resources and we set `applicationIconImage` ourselves.

internal import AppKit

/// Applies the appearance-correct Dock icon.
enum DockIcon {
    /// Dark PNG name in the app bundle.
    static let darkResource = "hestia-app-icon-dark"
    /// Light PNG name in the app bundle.
    static let lightResource = "hestia-app-icon-light"

    /// Sets the Dock image for the current appearance. Falls back to dark.
    static func apply() {
        let image = load(named: shouldUseLight ? lightResource : darkResource)
            ?? load(named: darkResource)
        if let image {
            NSApp.applicationIconImage = image
        }
    }

    /// Re-applies when the user flips System Settings → Appearance.
    static func startWatching() {
        DistributedNotificationCenter.default.addObserver(
            forName: Notification.Name("AppleInterfaceThemeChangedNotification"),
            object: nil,
            queue: .main
        ) { _ in
            apply()
        }
    }

    /// Light appearance uses the plaster PNG. Everything else uses dark.
    private static var shouldUseLight: Bool {
        NSApp.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .aqua
    }

    private static func load(named: String) -> NSImage? {
        if let url = Bundle.main.url(forResource: named, withExtension: "png") {
            return NSImage(contentsOf: url)
        }
        let fallback = Bundle.main.bundleURL
            .appendingPathComponent("Contents/Resources/\(named).png")
        return NSImage(contentsOf: fallback)
    }
}

/// Applies the Dock icon after launch.
final class HestiaAppDelegate: NSObject, NSApplicationDelegate {
    /// Sets the Dock icon and listens for appearance flips.
    func applicationDidFinishLaunching(_ notification: Notification) {
        DockIcon.apply()
        DockIcon.startWatching()
    }
}
