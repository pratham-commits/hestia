// Full Disk Access check. There is no public "is FDA on?" API, so we try to
// read a known protected file. If that file exists and we cannot read it,
// FDA is off.
// Swift note: `enum` here is a namespace for a couple of functions.

internal import AppKit
internal import Foundation

/// Full Disk Access via canary reads. There is no public FDA API.
enum FullDiskAccess {
    /// UserDefaults key. Once the user has seen the first-run screen, we never
    /// fill the window with it again — that was the quit-and-grant loop.
    private static let finishedSetupKey = "hestia.finishedFullDiskAccessSetup"

    /// Whether the first-run Full Disk Access screen should stay dismissed.
    static var didFinishSetup: Bool {
        UserDefaults.standard.bool(forKey: finishedSetupKey)
    }

    /// Whether the first-run gate should fill the window.
    static func shouldShowFirstRunGate(granted: Bool, setupFinished: Bool) -> Bool {
        !granted && !setupFinished
    }

    /// Remembers that the user already went through Full Disk Access setup.
    static func markSetupFinished() {
        UserDefaults.standard.set(true, forKey: finishedSetupKey)
    }

    /// Whether a known protected path is readable.
    static func isGranted() -> Bool {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let canaries = [
            home.appendingPathComponent("Library/Mail"),
            home.appendingPathComponent("Library/Messages"),
            URL(fileURLWithPath: "/Library/Application Support/com.apple.TCC/TCC.db"),
            home.appendingPathComponent("Library/Safari/CloudAutoFillLevelDB"),
        ]
        var sawProtected = false
        for url in canaries {
            var isDir: ObjCBool = false
            let exists = FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir)
            if !exists { continue }
            sawProtected = true
            if canRead(url, isDirectory: isDir.boolValue) {
                return true
            }
        }
        // If none of the canaries exist (brand-new Mac), do not block the user.
        return !sawProtected
    }

    /// Opens or lists `url`. `isReadableFile` is a false negative on TCC.db.
    private static func canRead(_ url: URL, isDirectory: Bool) -> Bool {
        if isDirectory {
            return (try? FileManager.default.contentsOfDirectory(atPath: url.path)) != nil
        }
        return (try? FileHandle(forReadingFrom: url)) != nil
    }

    /// Opens Privacy & Security → Full Disk Access on macOS 14+.
    static func openSystemSettings() {
        let urls = [
            "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?Privacy_AllFiles",
            "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles",
        ]
        for string in urls {
            if let url = URL(string: string), NSWorkspace.shared.open(url) {
                return
            }
        }
    }

    /// Quits and opens this same `Hestia.app`. A Full Disk Access grant does
    /// not apply to the process that was already running when the switch flipped.
    ///
    /// Sleeps off the main thread, then `open` with argv. No shell, so a quote
    /// in the install path cannot become extra commands.
    static func relaunchApp() {
        let path = Bundle.main.bundlePath
        DispatchQueue.global().async {
            Thread.sleep(forTimeInterval: 0.4)
            let task = Process()
            task.executableURL = URL(fileURLWithPath: "/usr/bin/open")
            task.arguments = [path]
            try? task.run()
        }
        NSApp.terminate(nil)
    }
}
