// Full Disk Access check. There is no public "is FDA on?" API, so we try to
// read a known protected file. If that file exists and we cannot read it,
// FDA is off.
// Swift note: `enum` here is a namespace for a couple of functions.

internal import AppKit
internal import Foundation

/// Full Disk Access via canary reads. There is no public FDA API.
enum FullDiskAccess {
    /// Whether a known protected path is readable.
    static func isGranted() -> Bool {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let canaries = [
            URL(fileURLWithPath: "/Library/Application Support/com.apple.TCC/TCC.db"),
            home.appendingPathComponent("Library/Mail"),
            home.appendingPathComponent("Library/Messages"),
            home.appendingPathComponent("Library/Safari/CloudAutoFillLevelDB"),
        ]
        var sawProtected = false
        for url in canaries {
            var isDir: ObjCBool = false
            let exists = FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir)
            if !exists { continue }
            sawProtected = true
            if FileManager.default.isReadableFile(atPath: url.path) {
                return true
            }
            // Listing a protected directory also fails without FDA.
            if isDir.boolValue,
               let _ = try? FileManager.default.contentsOfDirectory(atPath: url.path) {
                return true
            }
        }
        // If none of the canaries exist (brand-new Mac), do not block the user.
        return !sawProtected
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
}
